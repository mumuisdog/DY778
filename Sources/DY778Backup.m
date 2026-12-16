// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778LiveAnalysis.h"
#import "DY778Backup.h"
#import "DY778BackupZip.h"
#import "DY778BackupPolicy.h"
#import "DY778Core.h"
#import "DY778RadarStore.h"
#import "DY778Recall.h"
#import "DY778EditHistory.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
static NSString *const BMain=@"com.dy778.douyin";
static BOOL BBusy;

static NSString *BCompletion;
NSString *DY778BackupTakeCompletion(void) { NSString *message=BCompletion; BCompletion=nil; return message; }
static NSURL *BSupport(void){return [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;}
static NSURL *BRoot(void){return [BSupport() URLByAppendingPathComponent:@"DY778Backup" isDirectory:YES];}
static NSURL *BChild(NSURL *root,NSString *name){return [root URLByAppendingPathComponent:name];}
static NSArray *BRoots(void){return @[@"DY778/Recall",@"DY778/EditHistory",@"DY778Radar",@"DY778/LiveEntryIcons"];}
static BOOL BFail(NSError **e,NSString *s){if(e)*e=[NSError errorWithDomain:@"DY778.Backup" code:2 userInfo:@{NSLocalizedDescriptionKey:s}];return NO;}
static BOOL BDirectory(NSURL *url,NSError **e){return [NSFileManager.defaultManager createDirectoryAtURL:url withIntermediateDirectories:YES attributes:@{NSFileProtectionKey:NSFileProtectionCompleteUntilFirstUserAuthentication} error:e];}
static BOOL BWritePlist(id value,NSURL *url,NSError **e){NSData *d=[NSPropertyListSerialization dataWithPropertyList:value format:NSPropertyListBinaryFormat_v1_0 options:0 error:e];return d && [d writeToURL:url options:NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:e];}
static id BReadPlist(NSURL *url){NSData *d=[NSData dataWithContentsOfURL:url];return d?[NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:nil]:nil;}
static NSDictionary *BDomain(NSString *domain){return [NSUserDefaults.standardUserDefaults persistentDomainForName:domain]?:@{};}
static BOOL BExists(NSURL *url){return [NSFileManager.defaultManager fileExistsAtPath:url.path];}
BOOL DY778BackupHasPendingOperation(void) {
    NSURL *root=BRoot();
    return BExists(BChild(root,@"pending/operation.plist")) || BExists(BChild(root,@"journal/info.plist"));
}
static BOOL BCopy(NSURL *from,NSURL *to,NSError **e){return BDirectory(to.URLByDeletingLastPathComponent,e)&&[NSFileManager.defaultManager copyItemAtURL:from toURL:to error:e];}
static BOOL BRemove(NSURL *url,NSError **e){return !BExists(url)||[NSFileManager.defaultManager removeItemAtURL:url error:e];}
static NSURL *BTemporary(NSError **e){NSURL *u=BChild(BRoot(),NSUUID.UUID.UUIDString);if(!BDirectory(u,e))return nil;[BRoot() setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];return u;}
NSString *DY778BackupStatus(void){NSDictionary *pending=BReadPlist(BChild(BChild(BRoot(),@"pending"),@"operation.plist"));if(pending)return [pending[@"action"] isEqual:@"clear"]?@"已安排清空 · 完全退出並重開抖音後生效":@"已校驗還原 · 完全退出並重開抖音後生效";id status=BReadPlist(BChild(BRoot(),@"status.plist"));return [status isKindOfClass:NSString.class]?status:@"完整配置與本地記錄 · 按原帳號保留歸屬";}
static void BStatus(NSString *s){BDirectory(BRoot(),nil);BWritePlist(s,BChild(BRoot(),@"status.plist"),nil);}
static NSSet<NSString *> *BReferencedIcons(NSDictionary *preferences) {
    NSMutableSet *files=[NSMutableSet set];
    for (NSString *key in preferences) {
        if (![key hasPrefix:@"liveEntries.icon."] &&
            ![@[@"comments.sortAsset.light",@"comments.sortAsset.dark",@"aiComment.icon"] containsObject:key]) continue;
        id value=preferences[key];
        if ([value isKindOfClass:NSString.class] && [value hasPrefix:@"asset:"])
            [files addObject:[@"stores/DY778/LiveEntryIcons/" stringByAppendingString:[value substringFromIndex:6]]];
    }
    return files;
}

static BOOL BCollect(NSURL *support,NSURL *stage,NSMutableDictionary *files,NSMutableSet *accounts,NSSet *icons,NSError **error){
    NSFileManager *fm=NSFileManager.defaultManager;NSUInteger bytes=0,visited=0;
    for(NSURL *existing in files.allValues){NSDictionary *a=[fm attributesOfItemAtPath:existing.path error:error];if(!a)return NO;bytes+=[a[NSFileSize] unsignedIntegerValue];if(bytes>128*1024*1024)return BFail(error,@"配置總大小超過 128 MB，無法匯出完整備份");}
    for(NSString *component in BRoots()){
        NSURL *dir=BChild(support,component);if(!BExists(dir))continue;
        __block NSError *enumerationError;NSDirectoryEnumerator *enumerator=[fm enumeratorAtURL:dir includingPropertiesForKeys:@[NSURLIsSymbolicLinkKey,NSURLIsRegularFileKey,NSURLIsDirectoryKey] options:0 errorHandler:^BOOL(NSURL *url,NSError *e){enumerationError=e;return NO;}];
        if(!enumerator)return BFail(error,@"無法讀取插件記錄目錄");
        for(NSURL *url in enumerator){if(++visited>50000)return BFail(error,@"記錄目錄數量過多，請先整理後備份");NSDictionary *a=[fm attributesOfItemAtPath:url.path error:error];if(!a)return NO;if([a[NSFileType] isEqual:NSFileTypeSymbolicLink])return BFail(error,@"插件記錄目錄包含連結，備份已停止");if([a[NSFileType] isEqual:NSFileTypeDirectory])continue;if(![a[NSFileType] isEqual:NSFileTypeRegular])return BFail(error,@"插件記錄目錄包含不支援的檔案類型");
            NSString *relative=[url.path substringFromIndex:support.path.length+1],*name=[@"stores/" stringByAppendingString:relative];if(!DY778BackupEntryAllowed(name) || ([name hasPrefix:@"stores/DY778/LiveEntryIcons/"] && ![icons containsObject:name]))continue;
            if([a[NSFileSize] unsignedLongLongValue]>128*1024*1024)return BFail(error,@"單個記錄檔案超過 128 MB，無法生成完整備份");
            NSURL *target=BChild(stage,name);if(!BDirectory(target.URLByDeletingLastPathComponent,error))return NO;
            if([name hasSuffix:@".sqlite"]){if(!DY778BackupDatabaseSnapshot(url,target,error))return NO;NSArray *ids=DY778BackupDatabaseAccounts(target,[name containsString:@"/Recall/"],error);if(!ids)return NO;[accounts addObjectsFromArray:ids];}
            else{if(![fm copyItemAtURL:url toURL:target error:error])return NO;if([name hasPrefix:@"stores/DY778Radar/"]){NSData *d=[NSData dataWithContentsOfURL:target];id doc=[NSJSONSerialization JSONObjectWithData:d options:0 error:nil];if(!DY778RadarBackupDocumentValid(doc,url.lastPathComponent))return BFail(error,@"特別關心的帳號記錄格式無效，未生成不完整備份");[accounts addObject:doc[@"account"]];}}
            NSDictionary *saved=[fm attributesOfItemAtPath:target.path error:error];if(!saved)return NO;NSUInteger size=[saved[NSFileSize] unsignedIntegerValue];if(size>128*1024*1024-bytes || files.count>=9999)return BFail(error,@"完整備份超過 128 MB 或檔案數量上限，未匯出部分備份");bytes+=size;
            files[name]=target;
        }
        if(enumerationError){if(error)*error=enumerationError;return NO;}
    }return YES;
}
static BOOL BWriteArchive(NSURL *stage,NSURL *zip,NSMutableDictionary *files,NSDictionary *preferences,NSSet *accounts,NSError **error) {
    NSMutableDictionary *hashes=[NSMutableDictionary new];
    for (NSString *name in files) {
        NSData *data=[NSData dataWithContentsOfURL:files[name] options:NSDataReadingMappedIfSafe error:error];
        if (!data) return NO;
        hashes[name]=@{@"size":@(data.length),@"sha256":DY778BackupDigest(data)};
    }
    if (!DY778BackupValidateIconFiles(preferences,hashes,error)) return NO;
    NSDictionary *manifest=@{@"format":@"com.dy778.backup",@"schema":@1,@"version":DY778Version,
        @"created":@((long long)NSDate.date.timeIntervalSince1970),
        @"accounts":[accounts.allObjects sortedArrayUsingSelector:@selector(compare:)],@"files":hashes};
    NSData *encoded=[NSJSONSerialization dataWithJSONObject:manifest options:NSJSONWritingPrettyPrinted error:error];
    NSURL *path=BChild(stage,@"manifest.json");
    if (!encoded || ![encoded writeToURL:path options:NSDataWritingAtomic error:error]) return NO;
    files[@"manifest.json"]=path;
    return DY778BackupZipWrite(files,zip,error);
}
static NSDictionary *BValidate(NSDictionary *items,NSError **error){
    NSDictionary *manifest=DY778BackupValidateManifest(items,DY778DefaultValues(),error);if(!manifest)return nil;
    for(NSString *name in items)if([name hasPrefix:@"stores/DY778Radar/"]){id doc=[NSJSONSerialization JSONObjectWithData:items[name] options:0 error:nil];if(!DY778RadarBackupDocumentValid(doc,name.lastPathComponent)||![manifest[@"accounts"] containsObject:doc[@"account"]]){BFail(error,@"特別關心記錄的帳號歸屬或格式不匹配");return nil;}}
    return manifest;
}
static NSDictionary *BLoadStage(NSURL *stage,NSError **e){return DY778BackupZipRead(BChild(stage,@"backup.zip"),e);}
static BOOL BStage(NSURL *candidate,NSString *action,NSError **e){
    NSURL *pending=BChild(BRoot(),@"pending"),*previous=BChild(BRoot(),@"previous-pending");if(!BWritePlist(@{@"action":action},BChild(candidate,@"operation.plist"),e))return NO;
    if(!BRemove(previous,e))return NO;BOOL had=BExists(pending);if(had && ![NSFileManager.defaultManager moveItemAtURL:pending toURL:previous error:e])return NO;
    if(![NSFileManager.defaultManager moveItemAtURL:candidate toURL:pending error:e]){if(had)[NSFileManager.defaultManager moveItemAtURL:previous toURL:pending error:nil];return NO;}BRemove(previous,nil);[NSNotificationCenter.defaultCenter postNotificationName:DY778PreferencesChangedNotification object:nil userInfo:@{@"key":@"backup.status"}];return YES;
}
static BOOL BRollback(NSURL *journal,NSDictionary *info,NSError **e){
    for(NSString *component in BRoots()){
        NSURL *live=BChild(BSupport(),component),*saved=BChild(BChild(journal,@"old"),component);if(!BRemove(live,e))return NO;if([info[@"present"] containsObject:component] && !BCopy(saved,live,e))return NO;
    }
    NSDictionary *main=BReadPlist(BChild(journal,@"main.plist"));if(![main isKindOfClass:NSDictionary.class])return BFail(e,@"還原回滾記錄不完整");
    [NSUserDefaults.standardUserDefaults setPersistentDomain:main forName:BMain];return [NSUserDefaults.standardUserDefaults synchronize];
}
static BOOL BApply(NSURL *pending,BOOL clear,NSError **error){
    NSDictionary *items=clear?nil:BLoadStage(pending,error),*manifest=clear?nil:BValidate(items,error);if(!clear&&!manifest)return NO;
    NSURL *next=BChild(pending,@"next"),*extract=BChild(pending,@"extracted");if(!BRemove(next,error)||!BRemove(extract,error)||!BDirectory(next,error)||!BDirectory(extract,error))return NO;
    NSFileManager *fm=NSFileManager.defaultManager;NSSet *accounts=[NSSet setWithArray:manifest[@"accounts"]?:@[]];
    for(NSString *component in BRoots()){NSURL *live=BChild(BSupport(),component),*target=BChild(next,component);if(!clear && ![component isEqual:@"DY778/LiveEntryIcons"] && BExists(live)){if(!BCopy(live,target,error))return NO;}else if(!BDirectory(target,error))return NO;}
    if(!clear){
        NSDictionary *prefs=[NSPropertyListSerialization propertyListWithData:items[@"preferences.plist"] options:NSPropertyListImmutable format:NULL error:nil];
        NSSet *icons=BReferencedIcons(DY778BackupFilteredPreferences(prefs));
        for(NSString *name in items){if(![name hasPrefix:@"stores/"] || ([name hasPrefix:@"stores/DY778/LiveEntryIcons/"] && ![icons containsObject:name]))continue;NSURL *file=BChild(extract,[name substringFromIndex:7]);if(!BDirectory(file.URLByDeletingLastPathComponent,error)||![items[name] writeToURL:file options:NSDataWritingAtomic error:error])return NO;}
        for(NSString *component in @[@"DY778/Recall/messages.sqlite",@"DY778/EditHistory/history.sqlite"]){NSURL *incoming=BChild(extract,component),*current=BChild(BSupport(),component),*target=BChild(next,component);BOOL recall=[component containsString:@"/Recall/"];
            if(BExists(incoming)){NSArray *ids=DY778BackupDatabaseAccounts(incoming,recall,error);if(!ids)return NO;for(NSString *uid in ids)if(![accounts containsObject:uid])return BFail(error,@"資料庫中的帳號不在備份清單中");}
            if(!BRemove(target,error))return NO;for(NSString *suffix in @[@"-wal",@"-shm"])if(!BRemove([NSURL fileURLWithPath:[target.path stringByAppendingString:suffix]],error))return NO;
            if(!DY778BackupDatabaseMerge(BExists(current)?current:nil,BExists(incoming)?incoming:nil,target,recall,accounts,error))return NO;
        }

        for(NSString *uid in accounts){NSURL *old=BChild(BChild(next,@"DY778Radar"),[NSString stringWithFormat:@"account-%@.json",uid]);if(!BRemove(old,error))return NO;}
        for(NSString *name in items){if(![name hasPrefix:@"stores/"]||[name hasSuffix:@".sqlite"]||([name hasPrefix:@"stores/DY778/LiveEntryIcons/"] && ![icons containsObject:name]))continue;NSString *relative=[name substringFromIndex:7];NSURL *dest=BChild(next,relative);if(!BRemove(dest,error)||!BCopy(BChild(extract,relative),dest,error))return NO;}
    }
    NSDictionary *currentMain=BDomain(BMain);NSDictionary *main;
    if(clear){main=@{};}
    else{NSDictionary *incomingMain=[NSPropertyListSerialization propertyListWithData:items[@"preferences.plist"] options:NSPropertyListImmutable format:NULL error:nil];main=DY778BackupMergePreferences(currentMain,incomingMain);}

    NSURL *journal=BChild(BRoot(),@"journal");if(!BRemove(journal,error)||!BDirectory(journal,error))return NO;NSMutableArray *present=[NSMutableArray new];
    for(NSString *component in BRoots()){NSURL *live=BChild(BSupport(),component);if(BExists(live)){if(!BCopy(live,BChild(BChild(journal,@"old"),component),error))return NO;[present addObject:component];}}
    if(!BWritePlist(currentMain,BChild(journal,@"main.plist"),error))return NO;
    NSDictionary *info=@{@"phase":@"ready",@"present":present};if(!BWritePlist(info,BChild(journal,@"info.plist"),error))return NO;
    BOOL ok=YES;for(NSString *component in BRoots()){NSURL *live=BChild(BSupport(),component);if(!BRemove(live,error)||!BDirectory(live.URLByDeletingLastPathComponent,error)||![fm moveItemAtURL:BChild(next,component) toURL:live error:error]){ok=NO;break;}}
    if(ok){[NSUserDefaults.standardUserDefaults setPersistentDomain:main forName:BMain];ok=[NSUserDefaults.standardUserDefaults synchronize];if(!ok)BFail(error,@"配置暫時無法寫入，正在回滾");}
    if(ok)ok=BWritePlist(@{@"phase":@"committed",@"present":present,@"clear":@(clear)},BChild(journal,@"info.plist"),error);
    if(!ok){NSError *rollback;BOOL recovered=BRollback(journal,info,&rollback);if(recovered)BRemove(journal,nil);else if(error)*error=rollback;return NO;}
    if(clear)DY778LiveAnalysisClearCredentials();BRemove(pending,nil);BRemove(journal,nil);return YES;
}
BOOL DY778BackupApplyPending(void){@autoreleasepool{
    NSURL *journal=BChild(BRoot(),@"journal"),*pending=BChild(BRoot(),@"pending");NSDictionary *info=BReadPlist(BChild(journal,@"info.plist"));NSError *error;
    if([info[@"phase"] isEqual:@"ready"]){if(!BRollback(journal,info,&error)){BStatus(@"上次操作中斷，自動回滾暫未完成；請保留裝置空間後重啟");return NO;}BRemove(journal,nil);BRemove(pending,nil);BStatus(@"上次還原被中斷，已回滾到操作前的資料");return YES;}
    if([info[@"phase"] isEqual:@"committed"]){if([info[@"clear"] boolValue])DY778LiveAnalysisClearCredentials();BRemove(pending,nil);BRemove(journal,nil);BStatus(@"上次備份操作已應用");BCompletion=[info[@"clear"] boolValue] ? @"插件配置與記錄已清空" : @"備份還原完成";return YES;}
    NSDictionary *operation=BReadPlist(BChild(pending,@"operation.plist"));if(!operation)return YES;BOOL clear=[operation[@"action"] isEqual:@"clear"];
    if(!clear && ![operation[@"action"] isEqual:@"restore"]){BStatus(@"待還原操作格式無效，未更改資料");return YES;}
    BOOL success=BApply(pending,clear,&error);if(success){BCompletion=clear ? @"插件配置與記錄已清空" : @"備份還原完成";BStatus(clear?@"已清空插件配置與記錄；非互關次數及授權限制保持不變":@"已還原配置與記錄；帳號歸屬與非互關次數限制保持不變");}else{BStatus([@"還原未完成：" stringByAppendingString:error.localizedDescription?:@"請檢查裝置空間"]);if(!BExists(BChild(journal,@"info.plist")))BRemove(pending,nil);}
    return !BExists(BChild(journal,@"info.plist"));
}}

@interface DY778BackupPicker : NSObject <UIDocumentPickerDelegate>
@property(nonatomic,weak) UIViewController *source;
@property(nonatomic,strong) NSURL *temporary;
@property(nonatomic) BOOL importing;
@end
static DY778BackupPicker *BPicker;
@implementation DY778BackupPicker
- (void)finish{if(self.temporary)BRemove(self.temporary,nil);if(BPicker==self)BPicker=nil;BBusy=NO;}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller{[self finish];}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls{
    if(BPicker!=self)return;
    if(!self.importing){if(urls.firstObject)DY778SuccessToast(@"備份已儲存到所選位置");[self finish];return;}
    NSURL *url=urls.firstObject;if(!url){[self finish];return;}UIViewController *source=self.source;BOOL scoped=[url startAccessingSecurityScopedResource];DY778Toast(@"正在校驗備份檔案…");
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{NSError *error;NSURL *stage=BTemporary(&error);BOOL copied=NO;
        if(stage){NSFileCoordinator *coordinator=[[NSFileCoordinator alloc]initWithFilePresenter:nil];__block NSError *copyError;__block BOOL result=NO;[coordinator coordinateReadingItemAtURL:url options:0 error:&error byAccessor:^(NSURL *readURL){NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:readURL.path error:&copyError];if([attrs[NSFileSize] unsignedLongLongValue]<=128*1024*1024)result=BCopy(readURL,BChild(stage,@"backup.zip"),&copyError);else BFail(&copyError,@"備份 ZIP 超過 128 MB");}];copied=result;if(copyError)error=copyError;}
        if(scoped)[url stopAccessingSecurityScopedResource];NSDictionary *items=copied?DY778BackupZipRead(BChild(stage,@"backup.zip"),&error):nil,*manifest=items?BValidate(items,&error):nil;
        dispatch_async(dispatch_get_main_queue(),^{[self finish];if(!source.viewIfLoaded.window){if(stage)BRemove(stage,nil);return;}if(!manifest){if(stage)BRemove(stage,nil);DY778ShowNotice(source,@"無法還原",error.localizedDescription?:@"請選擇 DY778 匯出的備份 ZIP");return;}
            NSString *owner=DY778CurrentAccountID()?:@"";BOOL same=[manifest[@"accounts"] containsObject:owner];NSString *text=[NSString stringWithFormat:@"備份版本 %@，包含 %lu 個帳號的配置與記錄。\n\n%@\n\n特別關心名單、變化歷史、訊息及插件儲存的附件保持原帳號歸屬。互關關係在實際使用時重新查詢，不使用備份中的關係判定。Cookie、ttwid、非互關次數和授權狀態不參與還原。\n\n完全退出並重開抖音後應用；同帳號的資料將按備份恢復，未包含的其他帳號記錄保留。",manifest[@"version"]?:@"未知",(unsigned long)[manifest[@"accounts"] count],same?@"備份包含目前帳號。":@"備份未包含目前帳號：通用設定會恢復，帳號專屬記錄仍歸原帳號，切回原帳號後可見。"];

            UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"還原此備份？" message:text preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a){BRemove(stage,nil);}]];
            [alert addAction:[UIAlertAction actionWithTitle:@"確認還原" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a){if(BBusy){BRemove(stage,nil);DY778Toast(@"另一項備份操作正在進行");return;}NSError *e;if(BStage(stage,@"restore",&e)){DY778SuccessToast(@"備份已校驗並暫存");DY778ShowNotice(source,@"備份已暫存",@"請從背景完全關閉抖音後重新開啟，以應用配置與記錄。非互關次數限制不會改變。");}else{BRemove(stage,nil);DY778ShowNotice(source,@"暫存失敗",e.localizedDescription?:@"請檢查裝置空間");}}]];
            if(source.presentedViewController==controller)[controller dismissViewControllerAnimated:YES completion:^{[source presentViewController:alert animated:YES completion:nil];}];
            else if(!source.presentedViewController)[source presentViewController:alert animated:YES completion:nil];
            else {BRemove(stage,nil);DY778Toast(@"請關閉目前彈窗後重新選擇備份");}
        });
    });
}
@end
static BOOL BBegin(UIViewController *source){if(BBusy){DY778Toast(@"正在處理上一項備份操作，請稍候");return NO;}if(source.presentedViewController){DY778Toast(@"請先關閉目前彈窗");return NO;}BBusy=YES;return YES;}
void DY778BackupExport(UIViewController *source){
    if(!BBegin(source))return;NSDictionary *main=DY778BackupFilteredPreferences(BDomain(BMain));NSString *owner=DY778CurrentAccountID()?:@"";[DY778RadarStore.shared flush];DY778Toast(@"正在生成完整備份…");
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{__block NSError *error;NSURL *stage=BTemporary(&error);NSMutableDictionary *files=[NSMutableDictionary new];NSMutableSet *accounts=[NSMutableSet new];if(DY778BackupAccountID(owner))[accounts addObject:owner];
        for(NSString *key in @[@"spark.settings",@"displayStats.accounts"])if([main[key] isKindOfClass:NSDictionary.class])for(NSString *uid in main[key])if(DY778BackupAccountID(uid))[accounts addObject:uid];
        BOOL ok=stage && DY778BackupValidatePreferences(main,&error);
        if(ok){NSURL *url=BChild(stage,@"preferences.plist");ok=BWritePlist(main,url,&error);if(ok)files[@"preferences.plist"]=url;}
        if(ok){__block BOOL collected=NO;DY778RecallWithBackupRead(^{DY778EditWithBackupRead(^{[DY778RadarStore.shared performBackupRead:^{collected=BCollect(BSupport(),stage,files,accounts,BReferencedIcons(main),&error);}];});});ok=collected;}
        NSDateFormatter *format=[NSDateFormatter new];format.locale=[[NSLocale alloc]initWithLocaleIdentifier:@"en_US_POSIX"];format.timeZone=[NSTimeZone timeZoneWithName:@"Asia/Shanghai"];format.dateFormat=@"yyyyMMdd_HHmmss_SSS";NSURL *zip=BChild(stage,[NSString stringWithFormat:@"DY778_backup_%@.zip",[format stringFromDate:NSDate.date]]);
        if(ok)ok=BWriteArchive(stage,zip,files,main,accounts,&error);
        dispatch_async(dispatch_get_main_queue(),^{if(!ok || !source.viewIfLoaded.window){BBusy=NO;if(stage)BRemove(stage,nil);if(source.viewIfLoaded.window)DY778ShowNotice(source,@"備份失敗",error.localizedDescription?:@"請檢查儲存空間");return;}
            UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc]initForExportingURLs:@[zip] asCopy:YES];DY778BackupPicker *delegate=[DY778BackupPicker new];delegate.source=source;delegate.temporary=stage;BPicker=delegate;picker.delegate=delegate;[source presentViewController:picker animated:YES completion:nil];
        });
    });
}
void DY778BackupImport(UIViewController *source){if(!BBegin(source))return;UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:@[UTTypeZIP] asCopy:YES];picker.allowsMultipleSelection=NO;DY778BackupPicker *delegate=[DY778BackupPicker new];delegate.source=source;delegate.importing=YES;BPicker=delegate;picker.delegate=delegate;[source presentViewController:picker animated:YES completion:nil];}
void DY778BackupClear(UIViewController *source){if(BBusy){DY778Toast(@"請等待備份操作完成");return;}
    DY778Confirm(source,@"清空全部插件配置與記錄？",@"將刪除本機所有帳號的插件配置、特別關心名單和變化歷史、訊息留存與編輯歷史，以及本功能儲存的憑證。抖音帳號不會退出。非互關次數與授權限制保持不變。建議先備份。",@"繼續",YES,^{
        DY778Confirm(source,@"最後確認：清空無法撤銷",@"確認後將於下次完全重啟抖音時清空。已匯出的備份檔案仍保留；備份也不能增加或重置非互關次數。",@"確認清空",YES,^{NSError *error;NSURL *stage=BTemporary(&error);if(stage && BStage(stage,@"clear",&error)){DY778SuccessToast(@"已安排清空操作");DY778ShowNotice(source,@"已安排清空",@"請完全退出並重新開啟抖音。清空只作用於插件配置與本地記錄，次數限制不變。");}else{if(stage)BRemove(stage,nil);DY778ShowNotice(source,@"無法安排清空",error.localizedDescription?:@"請檢查儲存空間");}});
    });
}
