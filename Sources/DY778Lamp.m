// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778Lamp.h"
#import "DY778LampModel.h"
#import "DY778LampNative.h"
#import "DY778LampJournal.h"
#import "DY778Core.h"
#import "DY778AccountScope.h"
#import "DY778LiveIdentity.h"
#import "DY778LiveTools.h"
#import "DY778LiveRoomContext.h"
#import "DY778LiveAnalysisNative.h"
#include <math.h>

static NSUInteger LPMask(void) { return DY778Bool(@"lamp.autoRenew") ? 2u : 0u; }
static NSString *LPDay(void) {

    static NSString *cached; static long long cachedDay;
    NSDate *now=NSDate.date; long long day=(long long)floor((now.timeIntervalSince1970+8*3600)/86400);
    if (!cached || cachedDay!=day) {
        NSDateFormatter *formatter=[NSDateFormatter new]; formatter.locale=[[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
        formatter.timeZone=[NSTimeZone timeZoneWithName:@"Asia/Shanghai"]; formatter.dateFormat=@"yyyy-MM-dd";
        cached=[formatter stringFromDate:now]; cachedDay=day;
    }
    return cached;
}
static void LPMain(dispatch_block_t block) { if (NSThread.isMainThread) block(); else dispatch_async(dispatch_get_main_queue(),block); }
@class DY778LampRun;
static DY778LampRun *LPActive;
static char LPVisitKey;

@interface DY778LampVisit : NSObject
@property(nonatomic,copy) NSString *room,*account,*day;
@property(nonatomic) NSUInteger generation,mask;
@property(nonatomic,strong) DY778LampRun *run;
@end
@implementation DY778LampVisit @end
@interface DY778LampRun : NSObject
@property(nonatomic,weak) UIViewController *owner;
@property(nonatomic,copy) NSString *room,*account,*anchor,*day;
@property(nonatomic) NSUInteger generation,mask,serial,reads,contextTries,prepareTries,resetRetries;
@property(nonatomic) unsigned long mutation;
@property(nonatomic) NSInteger taskType;
@property(nonatomic) BOOL finished,done,renewDone,allCostsKnown,submitted,crossedDay;
@property(nonatomic) long long totalCost;
@property(nonatomic,strong) NSDictionary *context,*snapshot,*task,*prepared;
@property(nonatomic,strong) NSNumber *before,*receipt;
@property(nonatomic,strong) id readTask;
- (BOOL)scopeValid;
- (BOOL)current;
- (void)start;
- (void)cancel;

- (void)finish:(NSString *)reason;
- (BOOL)retryDailyReset;

- (void)readSnapshot:(BOOL)verification;
- (void)chooseStep;
- (void)readBefore;
- (void)reserveAndSend;
- (void)readAfter;
@end
@implementation DY778LampRun
- (BOOL)scopeValid {
    return self.owner && LPMask()==self.mask && self.mask && DY778AccountScopeMatches(self.account,self.generation) &&
        !DY778LiveIdentityAutomaticActionsPaused() && !DY778LiveIdentityBlocksAutomationForRoom(self.room) &&
        !DY778LiveIdentityGuestForRoom(self.room) && DY778LiveIdentityHasRoom(self.room) &&
        UIApplication.sharedApplication.applicationState==UIApplicationStateActive && self.owner.viewIfLoaded.window &&
        DY778LiveToolsOwnerIsCurrent(self.owner,self.room) && [DY778LiveContextRoomID(self.owner) isEqual:self.room] && [LPDay() isEqual:self.day];
}
- (BOOL)current { return !self.finished && LPActive==self && [self scopeValid]; }
- (void)cancel {

    self.finished=YES; self.serial++;
    DY778LANativeCancel(self.readTask); self.readTask=nil;
    self.context=nil; self.prepared=nil; self.snapshot=nil; self.task=nil;
    if (LPActive==self) LPActive=nil;
}
- (void)finish:(NSString *)reason {
    if (self.finished) return;

    BOOL completed=self.submitted && self.renewDone && self.allCostsKnown && self.totalCost==10 && [self current];
    BOOL refresh=self.submitted && DY778AccountScopeMatches(self.account,self.generation);
    self.done=YES; [self cancel];
    if (refresh) DY778LampNativeRefreshWallet();
    if (completed) {
        DY778LampRun *run=self;
        NSString *key=[NSString stringWithFormat:@"lamp/%@/%@/%@",self.account,self.anchor,self.day];
        DY778EnqueueLiveToast(key,@"lamp",@"續燈任務已完成，已消費 1 鑽",YES,self.owner.viewIfLoaded.window,
            ^BOOL { return [run scopeValid]; },nil);
    }
}

- (NSUInteger)waitForReply {
    NSUInteger token=++self.serial; __weak typeof(self) weak=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,15*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        DY778LampRun *run=weak; if (!run || run.finished || run.serial!=token) return;
        if (![run current]) { [run cancel]; return; }
        [run finish:run.submitted ? @"結果暫未確認，請到官方燈牌頁核對，本日不重複提交" : @"讀取超時，本次未操作"];
    }); return token;
}

- (BOOL)retryDailyReset {
    static const NSTimeInterval delays[]={2,10,30};
    if (!self.crossedDay || self.submitted || self.resetRetries>=sizeof(delays)/sizeof(*delays)) return NO;
    NSTimeInterval delay=delays[self.resetRetries++];
    __weak typeof(self) weak=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        DY778LampRun *run=weak;
        if (![run current]) { [run cancel]; return; }
        NSDictionary *context=DY778LampNativeContext(run.owner,run.room);
        if (![context[@"anchor"] isEqual:run.anchor]) { [run finish:@"主播資訊已變化，未繼續操作"]; return; }
        run.context=context;
        [run readSnapshot:NO];
    });
    return YES;
}
- (BOOL)accept:(NSUInteger)token {
    if (self.finished || self.serial!=token) return NO;
    self.serial++;
    if (![self current]) { [self cancel]; return NO; }
    return YES;
}
- (void)start {
    if (![self current]) { [self cancel]; return; }
    self.contextTries++;
    self.context=DY778LampNativeContext(self.owner,self.room);
    if (!self.context || !DY778LampNativeFollowed(self.context)) {
        if (self.contextTries>=8) {
            [self finish:self.context ? @"not_followed" : @"目前主播資訊尚未就緒，本次未操作"];
            return;
        }
        __weak typeof(self) weak=self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{ [weak start]; }); return;
    }
    self.anchor=self.context[@"anchor"];
    if ([self.anchor isEqual:self.account]) { [self finish:nil]; return; }
    self.allCostsKnown=YES; self.reads=0;
    [self readSnapshot:NO];
}
- (void)readSnapshot:(BOOL)verification {
    if (![self current]) { [self cancel]; return; }
    NSUInteger token=[self waitForReply]; self.reads++;
    __weak typeof(self) weak=self;
    NSDictionary *params=@{@"room_id":self.room,@"anchor_id":self.anchor,@"source":@2,@"request_scene":@1,@"action":@1};
    __block id nativeTask=nil;
    __block BOOL callbackArrived=NO;
    void (^reply)(id,NSError *)=[^(id response,NSError *error) {
        LPMain(^{
            callbackArrived=YES; DY778LampRun *run=weak; if (![run accept:token]) return; run.readTask=nil;
            NSDictionary *snapshot=error ? nil : DY778LampSnapshot(response,run.anchor);
            BOOL confirmed=verification && snapshot && [snapshot[@"status"] isEqual:@"1"] && DY778LampTaskDone(snapshot,1);
            if (verification && !confirmed) {
                if (run.reads<4) {
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(run.reads*NSEC_PER_SEC)),dispatch_get_main_queue(),^{ [weak readSnapshot:YES]; });
                } else [run finish:@"任務結果尚未確認，請到官方燈牌頁核對，本日不重複提交"];
                return;
            }
            BOOL missingTask=[snapshot[@"status"] isEqual:@"1"] && !snapshot[@"tasks"][@"1"];
            if (!verification && (!snapshot || missingTask) && run.reads<3) {

                dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(run.reads*NSEC_PER_SEC)),
                               dispatch_get_main_queue(),^{ [weak readSnapshot:NO]; });
                return;
            }
            if (!snapshot) {
                if (![run retryDailyReset]) [run finish:@"未取得可確認的燈牌任務，本次未操作"];
                return;
            }
            run.snapshot=snapshot;
            if (verification) {
                run.renewDone=YES;
                [run readAfter];
            } else [run chooseStep];
        });
    } copy];
    __block BOOL started=NO;
    DY778LiveIdentityPerformForRoom(self.room,NO,^{ started=DY778LANativeGet(@"/webcast/fansclub/homepage/",params,12,reply,&nativeTask); });
    if (!started) { if ([self accept:token]) [self finish:@"燈牌任務讀取暫不可用，本次未操作"]; }
    else if (!callbackArrived && !self.finished && self.serial==token) self.readTask=nativeTask;
}
- (void)chooseStep {
    if (![self current]) { [self cancel]; return; }
    if (![self.snapshot[@"member"] boolValue]) { [self finish:@"not_member"]; return; }
    if (!DY778LampNativeFollowed(self.context)) { [self finish:@"not_followed"]; return; }
    if (![self.snapshot[@"status"] isEqual:@"1"]) { [self finish:@"lamp_not_lit"];return; }
    if (self.renewDone) { [self finish:nil]; return; }
    if (DY778LampTaskDone(self.snapshot,1)) {
        if (![self retryDailyReset]) [self finish:@"already_completed"];
        return;
    }
    NSInteger next=1;
    NSDictionary *task=DY778LampTask(self.snapshot,1);
    if (!task || ![task[@"price"] isEqual:@"1"]) { [self finish:@"task_not_eligible"]; return; }
    self.taskType=next; self.task=task;
    BOOL observed=DY778LampNativeObserve();
    self.prepared=observed ? DY778LampNativePrepare(self.context,self.snapshot,task) : nil;
    if (!self.prepared) {
        if (++self.prepareTries<8) {
            __weak typeof(self) weak=self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
                DY778LampRun *run=weak; if (![run current]) { [run cancel]; return; }
                run.context=DY778LampNativeContext(run.owner,run.room);
                if (run.context && ![run.context[@"anchor"] isEqual:run.anchor]) { [run finish:@"主播資訊已變化，未繼續操作"]; return; }
                [run chooseStep];
            }); return;
        }
        [self finish:[NSString stringWithFormat:@"%@，本次未操作",observed ? DY778LampNativeLastIssue() : @"贈禮或餘額回執觀察未就緒"]]; return;
    }
    self.prepareTries=0; [self readBefore];
}
- (void)readBefore {
    if (![self current]) { [self cancel]; return; }
    if (DY778LampNativeBusy()) {
        if (![self retryDailyReset]) [self finish:@"另有贈禮正在處理，本次自動任務已暫停"];
        return;
    }
    self.mutation=DY778LampNativeMutation();
    NSUInteger token=[self waitForReply]; __weak typeof(self) weak=self;
    BOOL started=DY778LampNativeWallet(^(id response,NSError *error) {
        LPMain(^{
            DY778LampRun *run=weak; if (![run accept:token]) return;
            run.before=error ? nil : DY778LampWalletBalance(response,run.account);
            if (!run.before || run.mutation!=DY778LampNativeMutation() || DY778LampNativeBusy()) { [run finish:@"餘額尚未確認或正在變化，本次自動任務已暫停"]; return; }
            if (run.before.longLongValue<[run.task[@"price"] longLongValue]*10) { [run finish:@"鑽石餘額不足，未繼續操作"]; return; }
            [run reserveAndSend];
        });
    });
    if (!started && [self accept:token]) [self finish:@"餘額讀取暫不可用，未繼續操作"];
}
- (void)reserveAndSend {
    if (![self current]) { [self cancel]; return; }
    if (!DY778LampNativeFollowed(self.context)) { [self finish:nil]; return; }
    NSUInteger token=[self waitForReply]; __weak typeof(self) weak=self;
    DY778LampReserve(self.account,self.anchor,self.day,self.taskType,^(NSInteger reserved,dispatch_block_t undoUnsent) {
        DY778LampRun *run=weak;
        if (![run accept:token]) { if (undoUnsent) undoUnsent(); return; }
        if (reserved<=0) { [run finish:reserved==0 ? @"本日已保留該任務記錄，為避免重複消費，請到官方燈牌頁核對" : @"無法儲存任務記錄，未繼續操作"]; return; }
        if (run.mutation!=DY778LampNativeMutation() || DY778LampNativeBusy()) {
            undoUnsent(); [run finish:@"餘額正在變化，已停止自動操作"]; return;
        }

        NSUInteger receiptToken=[run waitForReply];
        __block BOOL sent=NO;
        DY778LiveIdentityPerformForRoom(run.room,NO,^{
            if (![run current] || !DY778LampNativeFollowed(run.context)) return;
            run.submitted=YES; run.allCostsKnown=NO;
            sent=DY778LampNativeSend(run.context,run.prepared,^(BOOL success,id data,NSError *error) {
                LPMain(^{
                    DY778LampRun *current=weak; if (![current accept:receiptToken]) return;
                    if (!success || error) { [current finish:@"未收到成功回執，請到官方燈牌頁核對，本日不重複提交"]; return; }
                    current.receipt=DY778LampReceiptBalance(data,current.task[@"gift"]);
                    current.reads=0;
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,400*NSEC_PER_MSEC),dispatch_get_main_queue(),^{ [weak readSnapshot:YES]; });
                });
            });
        });
        if (!sent) {
            run.submitted=NO;
            undoUnsent();
            if ([run accept:receiptToken])
                [run finish:@"送禮條件已變化，本次未提交"];
        }
    });
}
- (void)readAfter {
    if (![self current]) { [self cancel]; return; }
    NSUInteger token=[self waitForReply]; __weak typeof(self) weak=self;
    BOOL started=DY778LampNativeWallet(^(id response,NSError *error) {
        LPMain(^{
            DY778LampRun *run=weak; if (![run accept:token]) return;
            NSNumber *after=error ? nil : DY778LampWalletBalance(response,run.account);
            NSNumber *cost=DY778LampActualCost(run.before,run.receipt,after,[run.task[@"price"] longLongValue],
                run.mutation==DY778LampNativeMutation() && !DY778LampNativeBusy());
            if (!cost) { run.allCostsKnown=NO; [run finish:@"請核對官方消費記錄"]; return; }
            run.totalCost+=cost.longLongValue; run.allCostsKnown=YES;
            run.before=nil; run.receipt=nil; run.prepared=nil; run.task=nil;
            [run chooseStep];
        });
    });
    if (!started && [self accept:token]) { self.allCostsKnown=NO; [self finish:@"請核對官方消費記錄"]; }
}
@end
void DY778LampDeactivate(UIViewController *owner) {
    if (!NSThread.isMainThread) { __weak UIViewController *weak=owner; LPMain(^{ DY778LampDeactivate(weak); }); return; }
    DY778LampVisit *visit=owner ? objc_getAssociatedObject(owner,&LPVisitKey) : nil;
    [visit.run cancel]; if (owner) objc_setAssociatedObject(owner,&LPVisitKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
void DY778LampRefresh(UIViewController *owner,NSString *room) {
    if (!NSThread.isMainThread || !owner) return;

    NSUInteger mask=LPMask();
    if (!mask || !room.length) { DY778LampDeactivate(owner); return; }
    if (LPActive && ![LPActive current]) [LPActive cancel];
    if (!owner.viewIfLoaded.window || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive ||
        !DY778LiveToolsOwnerIsCurrent(owner,room) || DY778LiveIdentityAutomaticActionsPaused() ||
        DY778LiveIdentityGuestForRoom(room) || DY778LiveIdentityBlocksAutomationForRoom(room) ||
        !DY778LiveIdentityHasRoom(room)) return;
    (void)DY778CurrentAccountID(); NSUInteger generation=0; NSString *account=DY778AccountScopeCaptureKnownID(&generation);
    if (!account.length) return;
    DY778LampVisit *visit=objc_getAssociatedObject(owner,&LPVisitKey);
    NSString *day=LPDay();
    BOOL sameVisit=visit && [visit.room isEqual:room] && [visit.account isEqual:account] &&
        visit.generation==generation && visit.mask==mask;
    if (sameVisit && [visit.day isEqual:day]) {
        if (!visit.run.finished) return;
        if (visit.run.done) return;
    }
    BOOL crossedDay=sameVisit && [visit.day compare:day]==NSOrderedAscending;
    [visit.run cancel];
    if (LPActive && LPActive.owner!=owner) [LPActive cancel];
    visit=[DY778LampVisit new]; visit.room=room; visit.account=account; visit.generation=generation; visit.mask=mask; visit.day=day;
    DY778LampRun *run=[DY778LampRun new]; run.owner=owner; run.room=room; run.account=account; run.generation=generation;
    run.mask=mask; run.day=day; run.crossedDay=crossedDay; visit.run=run; LPActive=run;
    objc_setAssociatedObject(owner,&LPVisitKey,visit,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [run start];
}
