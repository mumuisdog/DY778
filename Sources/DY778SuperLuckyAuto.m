// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778SuperLuckyAuto.h"
#import "DY778SuperLuckyPolicy.h"
#include <math.h>

static NSString *SLAText(id value) {
    if ([value isKindOfClass:NSString.class]) return value;
    if ([value isKindOfClass:NSNumber.class]) return [value stringValue];
    return @"";
}
static BOOL SLAFlag(NSDictionary *d,NSString *key) {
    id value=[d objectForKey:key]; return [value isKindOfClass:NSNumber.class] && [value boolValue];
}
static double SLANumber(NSDictionary *d,NSString *key) {
    id value=[d objectForKey:key]; return [value isKindOfClass:NSNumber.class] ? [value doubleValue] : 0;
}
static BOOL SLASuccess(NSDictionary *response) {
    id code=[response objectForKey:@"status_code"];
    return [code isKindOfClass:NSNumber.class] && [code longLongValue]==0;
}
static NSDictionary *SLADetail(NSDictionary *response) {
    if (!SLASuccess(response)) return nil;
    if ([[response objectForKey:@"task_infos_v2"] isKindOfClass:NSArray.class]) return response;
    id data=[response objectForKey:@"data"];
    if (![data isKindOfClass:NSDictionary.class]) return response;
    NSMutableDictionary *detail=[NSMutableDictionary dictionaryWithDictionary:data];
    if (![detail objectForKey:@"status_code"]) [detail setObject:[response objectForKey:@"status_code"] forKey:@"status_code"];
    if (![detail objectForKey:@"server_time"] && [response objectForKey:@"server_time"])
        [detail setObject:[response objectForKey:@"server_time"] forKey:@"server_time"];
    return detail;
}
@implementation DY778SLAuto
@synthesize timing=_timing, operationDelay=_operationDelay, nextWakeTime=_nextWakeTime;
- (instancetype)init {
    if ((self=[super init])) { _records=[NSMutableDictionary new]; _order=[NSMutableArray new]; }
    return self;
}
- (NSMutableDictionary *)record { return _key ? [_records objectForKey:_key] : nil; }
- (void)status:(NSString *)status text:(NSString *)text {
    NSMutableDictionary *r=[self record];
    if (status) [r setObject:status forKey:@"status"];
    if (text) [r setObject:text forKey:@"statusText"];
}
- (void)abandonPendingAtTime:(NSTimeInterval)now {
    if (!_pending) return;
    NSMutableDictionary *r=[_records objectForKey:[_pending objectForKey:@"key"]];
    [r setObject:@(now) forKey:@"nextRead"];
    [r setObject:@(YES) forKey:@"needsRead"];

    _pending=nil;
    [r setObject:@(now) forKey:@"schedulerDue"];
}
- (void)observeViewingAccount:(NSString *)account room:(NSString *)room watching:(BOOL)watching now:(NSTimeInterval)now {
    NSString *a=account ?: @"", *r=room ?: @"";
    if (!isfinite(now)) { _watchRunning=NO; return; }
    BOOL same=[_watchAccount isEqual:a] && [_watchRoom isEqual:r];
    if (!same) _watchSeconds=0;
    else if (_watchRunning && now>=_watchAt) _watchSeconds=MIN(86400,_watchSeconds+now-_watchAt);
    _watchAccount=[a copy]; _watchRoom=[r copy]; _watchAt=now;
    _watchRunning=watching && a.length && r.length;
}
- (NSTimeInterval)watchedAtTime:(NSTimeInterval)now {
    if (![_watchAccount isEqual:_account] || ![_watchRoom isEqual:_room]) return 0;
    return MIN(86400,_watchSeconds+(_watchRunning ? MAX(0,now-_watchAt) : 0));
}
- (void)synchronizeAccount:(NSString *)account room:(NSString *)room seed:(NSDictionary *)seed
                   active:(BOOL)active now:(NSTimeInterval)now {
    _now=now;
    NSString *a=account ?: @"", *r=room ?: @"";
    BOOL wasActive=_active;
    BOOL changed=![_account isEqual:a] || ![_room isEqual:r];
    if (changed || !active) { _nextWakeTime=0; [[self record] removeObjectForKey:@"readyTimes"]; [self abandonPendingAtTime:now]; }
    if (changed) { _key=nil; _seed=nil; }
    _account=[a copy]; _room=[r copy]; _active=active && a.length && r.length;
    NSString *activity=SLAText([seed objectForKey:@"activityID"]);
    BOOL validSeed=activity.length && [SLAText([seed objectForKey:@"roomID"]) isEqual:r];
    if (_active && !validSeed) { [[self record] removeObjectForKey:@"readyTimes"]; [self abandonPendingAtTime:now]; _key=nil; _seed=nil; }
    if (_active && validSeed) {
        NSString *key=[NSString stringWithFormat:@"%@:%@:%@",a,r,activity];
        if (![_key isEqual:key]) {
            [self abandonPendingAtTime:now]; _key=[key copy];
            if (![_records objectForKey:key]) {
                [_records setObject:[NSMutableDictionary dictionaryWithDictionary:@{
                    @"attempts":[NSMutableDictionary new], @"commentTexts":[NSMutableDictionary new], @"status":@"loading", @"statusText":@"正在讀取本輪條件",
                    @"createdAt":@(now), @"nextRead":@(now)}] forKey:key];
                [_order addObject:key];

                while (_order.count>256) { [_records removeObjectForKey:[_order firstObject]]; [_order removeObjectAtIndex:0]; }
            }
            if (changed || !_seed || ![[self record] objectForKey:@"detail"] || now-SLANumber([self record],@"detailAt")>30) {
                [[self record] setObject:@(now) forKey:@"nextRead"];
                [[self record] setObject:@(YES) forKey:@"needsRead"];
            }
        }
        _seed=[seed copy];
    }
    if (changed || !wasActive) {
        for (NSMutableDictionary *record in _records.allValues) [[record objectForKey:@"attempts"] removeObjectForKey:@"watchHandoff"];
    }
    if (!wasActive || !_active) {
        [[self record] setObject:@(YES) forKey:@"needsRead"];
        [[self record] setObject:@(now) forKey:@"nextRead"];
    }
}
- (NSDictionary *)planAtTime:(NSTimeInterval)now {
    NSDictionary *r=[self record], *detail=[r objectForKey:@"detail"];
    if (!detail) return nil;

    NSMutableArray *tasks=[NSMutableArray new];
    id rawTasks=[detail objectForKey:@"task_infos_v2"];
    for (NSDictionary *task in [rawTasks isKindOfClass:NSArray.class] && [rawTasks count]<=32 ? rawTasks : @[]) {
        if (![task isKindOfClass:NSDictionary.class]) { [tasks addObject:task]; continue; }
        NSString *key=[@"comment:" stringByAppendingString:SLAText([task objectForKey:@"task_id"])];
        id type=[task objectForKey:@"task_type"],state=[task objectForKey:@"task_state"],comment=[task objectForKey:@"comment"];
        if ([type isKindOfClass:NSNumber.class] && [type integerValue]==3 &&
            [state isKindOfClass:NSNumber.class] && [state integerValue]==0 &&
            [comment isKindOfClass:NSDictionary.class] &&
            [[[r objectForKey:@"commentTexts"] objectForKey:key] isEqual:[comment objectForKey:@"text"]] &&
            [[[r objectForKey:@"attempts"] objectForKey:key] isEqual:@"ok"]) {
            NSMutableDictionary *done=[NSMutableDictionary dictionaryWithDictionary:task];
            [done setObject:@2 forKey:@"task_state"]; [tasks addObject:done];
        } else [tasks addObject:task];
    }
    if (tasks.count) {
        NSMutableDictionary *effective=[NSMutableDictionary dictionaryWithDictionary:detail];
        [effective setObject:tasks forKey:@"task_infos_v2"]; detail=effective;
    }
    double server=SLANumber(r,@"serverTime")+MAX(0,now-SLANumber(r,@"detailAt"));
    NSDictionary *plan=DY778SLParticipationPlanWithWatchTime(detail,_room,SLAText([_seed objectForKey:@"activityID"]),server,server,[self watchedAtTime:now]);
    double delay=isfinite(_operationDelay) ? MAX(0,MIN(5,_operationDelay)) : 0;
    if (SLAFlag(plan,@"watchAdmitted") && SLANumber(plan,@"remainingSeconds")<=SLANumber(plan,@"watchRemainingSeconds")+MAX(2,delay+1)) {
        NSMutableDictionary *skip=[NSMutableDictionary dictionaryWithDictionary:plan];
        [skip setObject:@"skip" forKey:@"action"]; [skip setObject:@"watch-time-insufficient" forKey:@"reason"];
        [skip setObject:@"剩餘時間不足以完成觀看任務並按設定等待報名" forKey:@"reasonText"];
        [skip setObject:@(NO) forKey:@"watchAdmitted"]; return skip;
    }
    return plan;
}
- (NSDictionary *)command:(NSString *)operation taskID:(NSString *)taskID body:(NSDictionary *)body now:(NSTimeInterval)now {
    NSMutableDictionary *r=[self record];
    NSString *actionKey=taskID.length ? [operation stringByAppendingFormat:@":%@",taskID] : operation;
    if (![operation isEqual:@"detail"]) {
        NSMutableDictionary *attempts=[r objectForKey:@"attempts"];
        if ([attempts objectForKey:actionKey]) return nil;

        if (!attempts.count && _timing.mode!=DY778TaskImmediate) {
            NSNumber *remaining=[[self planAtTime:now] objectForKey:@"remainingSeconds"];
            double wait=DY778TaskWait(_timing,remaining ? remaining.doubleValue : -1,[self watchedAtTime:now]);
            if (wait>0) {
                [r removeObjectForKey:@"readyTimes"];
                _nextWakeTime=now+(isfinite(wait) ? wait : 1);
                [self status:@"waiting" text:@"等待設定的自動參與時間"]; return nil;
            }
        }
        double delay=isfinite(_operationDelay) ? MAX(0,MIN(5,_operationDelay)) : 0;
        NSMutableDictionary *ready=[r objectForKey:@"readyTimes"];
        if (!ready) { ready=[NSMutableDictionary new]; [r setObject:ready forKey:@"readyTimes"]; }
        if (![ready objectForKey:actionKey]) [ready setObject:@(now) forKey:actionKey];
        if (now-[[ready objectForKey:actionKey] doubleValue]<delay) {
            _nextWakeTime=[[ready objectForKey:actionKey] doubleValue]+delay;
            [self status:@"waiting" text:@"條件已核對，正在按設定等待操作"]; return nil;
        }
        [ready removeObjectForKey:actionKey];
        [attempts setObject:@"unknown" forKey:actionKey];
        [r setObject:@0 forKey:@"verificationReads"];
    }
    _pending=[@{@"id":@(++_serial),@"key":_key,@"operation":operation,@"actionKey":actionKey,
        @"taskID":taskID ?: @"",@"body":body ?: @{},@"seed":_seed,@"roomID":_room,@"accountID":_account,@"startedAt":@(now)} copy];
    if ([operation isEqual:@"detail"]) [r setObject:@(now+30) forKey:@"nextRead"];
    _nextWakeTime=now+15;
    return _pending;
}
- (NSDictionary *)readAtTime:(NSTimeInterval)now {
    NSMutableDictionary *r=[self record];
    [r setObject:@([[r objectForKey:@"verificationReads"] unsignedIntegerValue]+1) forKey:@"verificationReads"];
    return [self command:@"detail" taskID:nil body:nil now:now];
}
- (NSDictionary *)nextCurrentCommandAtTime:(NSTimeInterval)now {
    _now=now; _nextWakeTime=0;
    if (!_active || !_key || !isfinite(now)) return nil;
    NSMutableDictionary *r=[self record];
    if (_pending && now-SLANumber(_pending,@"startedAt")>=15) {
        NSString *op=[_pending objectForKey:@"operation"];
        [self abandonPendingAtTime:now];
        [self status:@"waiting" text:[op isEqual:@"detail"] ? @"詳情查詢超時，稍後重試" : @"操作回執未確認，正在查詢狀態；不會重複執行"];
    }
    if (_pending) { _nextWakeTime=SLANumber(_pending,@"startedAt")+15; return nil; }
    NSDictionary *plan=[self planAtTime:now];
    if (!plan || SLAFlag(r,@"needsRead")) {
        _nextWakeTime=SLANumber(r,@"nextRead");
        return now>=_nextWakeTime ? [self readAtTime:now] : nil;
    }
    NSString *action=[plan objectForKey:@"action"];
    if ([action isEqual:@"joined"]) {
        [self status:@"joined" text:@"已由介面確認參與，請留在直播間等開獎"];
        return nil;
    }
    if ([action isEqual:@"expired"]) { [self status:@"expired" text:[plan objectForKey:@"reasonText"]]; return nil; }
    if ([action isEqual:@"skip"]) {
        [self status:@"skipped" text:[plan objectForKey:@"reasonText"]];
        _nextWakeTime=SLANumber(r,@"nextRead");
        return now>=_nextWakeTime ? [self readAtTime:now] : nil;
    }
    NSMutableDictionary *attempts=[r objectForKey:@"attempts"];
    if ([action isEqual:@"watch"] && [[attempts objectForKey:@"watchHandoff"] isEqual:@"failed"]) {
        [self status:@"waiting" text:@"官方觀看計時接續未確認，請從直播間福袋入口查看任務"];
        _nextWakeTime=SLANumber(r,@"nextRead");
        return now>=_nextWakeTime ? [self readAtTime:now] : nil;
    }
    if ([action isEqual:@"watch"] && ![attempts objectForKey:@"watchHandoff"]) {
        [self status:@"startingWatch" text:@"正在接續官方觀看任務"];
        return [self command:@"watchHandoff" taskID:nil body:@{@"watch":[plan objectForKey:@"watchData"],
            @"task_id":[plan objectForKey:@"watchTaskID"],@"task_activity_id":[plan objectForKey:@"taskActivityID"],@"remaining":[plan objectForKey:@"watchRemainingSeconds"]} now:now];
    }
    if ([action isEqual:@"watch"]) {
        BOOL estimating=SLANumber(plan,@"watchRemainingSeconds")>0;
        [self status:estimating ? @"watching" : @"verifyingWatch" text:estimating ?
            @"正在累計觀看時長，達標後將自動核對並參與" : @"觀看倒數計時已結束，正在等待官方確認資格"];
        _nextWakeTime=SLANumber(r,@"nextRead");
        return now>=_nextWakeTime ? [self readAtTime:now] : nil;
    }
    NSString *taskID=[action isEqual:@"comment"] ? [plan objectForKey:@"commentTaskID"] :
        [action isEqual:@"shopFans"] ? [plan objectForKey:@"shopFansTaskID"] :
        [action isEqual:@"startWatch"] ? [plan objectForKey:@"watchTaskID"] : @"";
    NSString *actionKey=taskID.length ? [action stringByAppendingFormat:@":%@",taskID] : action;
    NSString *attempt=[attempts objectForKey:actionKey];

    if (attempt) {
        if ([attempt isEqual:@"failed"] && SLAFlag(plan,@"watchAdmitted")) {
            [self status:@"skipped" text:@"本輪其他參與任務未完成，已停止等待觀看並跳過"];
            _nextWakeTime=SLANumber(r,@"nextRead");
            return now>=_nextWakeTime ? [self readAtTime:now] : nil;
        }
        [self status:@"waiting" text:[attempt isEqual:@"failed"] ? @"本輪操作未成功，已停止重複嘗試；可查看官方介面" :
            @"已執行本輪操作，等待詳情確認；不會重複發評論或報名"];
        _nextWakeTime=SLANumber(r,@"nextRead");
        return now>=_nextWakeTime ? [self readAtTime:now] : nil;
    }
    if ([action isEqual:@"comment"] && [SLAText([plan objectForKey:@"comment"]) length]) {
        [self status:@"commenting" text:@"正在傳送本輪指定評論"];
        return [self command:action taskID:taskID body:@{@"content":[plan objectForKey:@"comment"]} now:now];
    }
    if ([action isEqual:@"shopFans"]) {
        NSString *buttonLabel=SLAText([plan objectForKey:@"buttonLabel"]);
        [self status:@"joiningShopFans" text:@"正在處理本場購物粉絲團與關注條件"];
        return [self command:action taskID:taskID body:@{@"room_id":_room,@"activity_id":[_seed objectForKey:@"activityID"],
            @"task_type":@6,@"buttonLabel":buttonLabel ?: @""} now:now];
    }
    if ([action isEqual:@"startWatch"]) {
        [self status:@"startingWatch" text:@"正在開啟官方觀看任務，確認後開始倒數計時"];
        return [self command:action taskID:taskID body:@{@"room_id":_room,@"activity_id":[_seed objectForKey:@"activityID"],
            @"has_participate":@(SLAFlag([r objectForKey:@"detail"],@"has_participate")),@"task_ids":[plan objectForKey:@"taskIDsCSV"] ?: @""} now:now];
    }
    if ([action isEqual:@"participate"]) {
        NSString *ids=[plan objectForKey:@"taskIDsCSV"] ?: @"";
        [self status:@"participating" text:@"條件已滿足，正在提交報名"];
        return [self command:action taskID:nil body:@{@"room_id":_room,@"activity_id":[_seed objectForKey:@"activityID"],
            @"has_participate":@(SLAFlag([r objectForKey:@"detail"],@"has_participate")),@"task_ids":ids} now:now];
    }
    [self status:@"waiting" text:@"本輪條件尚未確認，可從直播間原有福袋入口查看"];
    _nextWakeTime=SLANumber(r,@"nextRead");
    return now>=_nextWakeTime ? [self readAtTime:now] : nil;
}
- (BOOL)acceptResponse:(NSDictionary *)response error:(NSError *)error command:(NSDictionary *)command now:(NSTimeInterval)now {
    _now=now;
    if (!_active || !_pending || ![[_pending objectForKey:@"id"] isEqual:[command objectForKey:@"id"]] ||
        ![[_pending objectForKey:@"key"] isEqual:_key] || ![command isEqual:_pending]) return NO;
    NSString *op=[command objectForKey:@"operation"]; _pending=nil;
    NSMutableDictionary *r=[self record], *attempts=[r objectForKey:@"attempts"];
    [r setObject:@(now) forKey:@"schedulerDue"];
    if ([op isEqual:@"detail"]) {
        NSDictionary *detail=!error && [response isKindOfClass:NSDictionary.class] ? SLADetail(response) : nil;

        NSString *activity=SLAText([detail objectForKey:@"activity_id"]), *room=SLAText([detail objectForKey:@"room_id"]);
        if (!detail || (activity.length && ![activity isEqual:[_seed objectForKey:@"activityID"]]) || (room.length && ![room isEqual:_room])) {
            NSUInteger errors=[[r objectForKey:@"readErrors"] unsignedIntegerValue]+1;
            [r setObject:@(errors) forKey:@"readErrors"]; [r setObject:@(now+(errors<3 ? 5 : 30)) forKey:@"nextRead"];

            [r setObject:@(YES) forKey:@"needsRead"];
            [self status:@"waiting" text:error.localizedDescription ?: @"詳情介面尚未返回有效條件，稍後重試"];
            return YES;
        }
        [r setObject:detail forKey:@"detail"]; [r setObject:@(now) forKey:@"detailAt"];
        double server=SLANumber(detail,@"server_time");
        [r setObject:@(server>0 ? server : NSDate.date.timeIntervalSince1970) forKey:@"serverTime"];
        [r setObject:@0 forKey:@"readErrors"]; [r setObject:@(NO) forKey:@"needsRead"];
        NSUInteger reads=[[r objectForKey:@"verificationReads"] unsignedIntegerValue];
        [r setObject:@(now+(reads<=4 ? (SLAFlag(r,@"fastVerification") ? 0.75 : 3) : 30)) forKey:@"nextRead"];
        NSDictionary *plan=[self planAtTime:now];
        if ([[plan objectForKey:@"action"] isEqual:@"watch"]) {
            double remaining=SLANumber(plan,@"watchRemainingSeconds");
            NSUInteger checks=remaining>0 ? 0 : [[r objectForKey:@"watchVerificationReads"] unsignedIntegerValue]+1;
            [r setObject:@(checks) forKey:@"watchVerificationReads"];

            [r setObject:@(now+(remaining>0 ? MIN(15,remaining) : checks<=3 ? 1 : 3)) forKey:@"nextRead"];
            [self status:remaining>0 ? @"watching" : @"verifyingWatch" text:remaining>0 ?
                @"正在累計觀看時長，達標後將自動核對並參與" : @"觀看倒數計時已結束，正在等待官方確認資格"];
        } else if ([[plan objectForKey:@"action"] isEqual:@"joined"]) [self status:@"joined" text:@"已由介面確認參與，請留在直播間等開獎"];
        else [self status:@"ready" text:[plan objectForKey:@"reasonText"] ?: @"已取得本輪條件"];
        return YES;
    }
    BOOL success=NO;
    if (!error) {
        if ([op isEqual:@"comment"] || [op isEqual:@"watchHandoff"]) success=SLAFlag(response,@"success");
        else if ([op isEqual:@"shopFans"]) success=SLAFlag(response,@"delivered") || (SLAFlag(response,@"taskAcknowledged") && SLASuccess(response));
        else success=SLASuccess(response);
    }
    [attempts setObject:success ? @"ok" : @"failed" forKey:[command objectForKey:@"actionKey"]];
    if (success && [op isEqual:@"comment"])
        [[r objectForKey:@"commentTexts"] setObject:[[command objectForKey:@"body"] objectForKey:@"content"] forKey:[command objectForKey:@"actionKey"]];
    [r setObject:@(now) forKey:@"schedulerDue"];
    if ([op isEqual:@"watchHandoff"]) {
        if (!success) [self status:@"waiting" text:@"官方觀看計時接續未確認，請從直播間福袋入口開啟任務"];
        [r setObject:@(now+1) forKey:@"nextRead"]; [r setObject:@(YES) forKey:@"needsRead"];
        return YES;
    }
    id started=[error.userInfo objectForKey:@"DY778SLNativeRequestStarted"];
    if ([error.domain isEqual:@"DY778.SuperLucky.Native"] && [started isKindOfClass:NSNumber.class] && ![started boolValue]) {

        [attempts removeObjectForKey:[command objectForKey:@"actionKey"]];
        NSUInteger deferred=[[r objectForKey:@"deferredCount"] unsignedIntegerValue]+1;
        [r setObject:@(deferred) forKey:@"deferredCount"];
        [r setObject:@(YES) forKey:@"needsRead"];
        [r setObject:@(now+(deferred<3 ? 5 : 30)) forKey:@"nextRead"];
        [self status:@"waiting" text:[error.localizedDescription stringByAppendingString:@"；尚未傳送操作，稍後重新檢查"]];
        return YES;
    }
    [r setObject:@(success) forKey:@"fastVerification"];
    [r setObject:@(YES) forKey:@"needsRead"]; [r setObject:@(now+(success ? 0.25 : 1)) forKey:@"nextRead"];
    NSString *statusText=nil;
    if ([op isEqual:@"shopFans"] && success) {
        NSString *follow=[response objectForKey:@"followAction"];
        statusText=[follow isEqual:@"dispatched"] ? @"入團與主播關注操作已提交，正在核對官方條件" :
            [follow isEqual:@"already"] ? @"主播已關注，正在核對購物粉絲團條件" : @"入團任務已提交，正在核對關注與任務狀態";
    }
    if (!statusText) statusText=success ? @"操作已返回成功，正在重新查詢本輪狀態" :
        error.localizedDescription ?: @"本輪操作未成功，將查詢狀態且不重複傳送";
    [self status:@"waiting" text:statusText];
    return YES;
}

- (NSDictionary *)seedFromCandidates:(NSArray *)seeds account:(NSString *)account room:(NSString *)room now:(NSTimeInterval)now {

    if (!seeds.count && _active && [_account isEqual:account] && [_room isEqual:room] && _seed && isfinite(now)) {
        NSDictionary *record=[self record];
        NSDictionary *plan=[self planAtTime:now];
        BOOL inFlight=_pending && now>=SLANumber(_pending,@"startedAt") && now-SLANumber(_pending,@"startedAt")<15;
        BOOL currentDetail=[record objectForKey:@"detail"] && SLANumber(plan,@"remainingSeconds")>0;
        if (inFlight || currentDetail) return _seed;
    }
    NSMutableSet *candidateKeys=[NSMutableSet new];
    for (NSDictionary *candidate in seeds) [candidateKeys addObject:[NSString stringWithFormat:@"%@:%@:%@",account,room,[candidate objectForKey:@"activityID"]]];
    _candidateKeys=[candidateKeys copy];
    NSDictionary *selected=nil; double earliest=INFINITY;
    for (NSDictionary *candidate in seeds) {
        NSString *key=[NSString stringWithFormat:@"%@:%@:%@",account,room,[candidate objectForKey:@"activityID"]];
        if (_pending && [[_pending objectForKey:@"key"] isEqual:key]) return candidate;
        NSDictionary *r=[_records objectForKey:key];
        double due=r ? SLANumber(r,@"schedulerDue") : 0;
        if ([@[@"joined",@"expired"] containsObject:[r objectForKey:@"status"] ?: @""]) due=INFINITY;
        if (due<earliest) { earliest=due; selected=candidate; }
    }
    if (earliest<=now) return selected;
    for (NSDictionary *candidate in seeds) if ([[candidate objectForKey:@"activityID"] isEqual:[_seed objectForKey:@"activityID"]]) return candidate;
    return selected ?: seeds.firstObject;
}
- (NSDictionary *)nextCommandAtTime:(NSTimeInterval)now {
    NSDictionary *command=[self nextCurrentCommandAtTime:now];
    [[self record] setObject:@(_nextWakeTime>0 ? _nextWakeTime : INFINITY) forKey:@"schedulerDue"];
    if (!_pending) for (NSString *key in _records) {
        NSString *prefix=[NSString stringWithFormat:@"%@:%@:",_account,_room];
        if (![key hasPrefix:prefix] || [key isEqual:_key] || ![_candidateKeys containsObject:key] ||
            [@[@"joined",@"expired"] containsObject:[[_records objectForKey:key] objectForKey:@"status"] ?: @""]) continue;
        double due=SLANumber([_records objectForKey:key],@"schedulerDue");
        if (isfinite(due) && (_nextWakeTime<=0 || due<_nextWakeTime)) _nextWakeTime=MAX(now+0.05,due);
    }
    return command;
}
- (NSDictionary *)snapshot {
    NSDictionary *r=[self record], *plan=[self planAtTime:_now];
    NSMutableDictionary *result=[NSMutableDictionary dictionaryWithDictionary:plan ?: @{}];
    [result setObject:_active ? [r objectForKey:@"status"] ?: @"waiting" : @"paused" forKey:@"status"];
    [result setObject:_active ? [r objectForKey:@"statusText"] ?: @"等待目前直播間的超級福袋活動資訊" : @"助手未執行，請開啟後留在目前直播間" forKey:@"statusText"];
    if ([r objectForKey:@"detail"]) [result setObject:[r objectForKey:@"detail"] forKey:@"detail"];
    [result setObject:_room ?: @"" forKey:@"roomID"];
    [result setObject:_account ?: @"" forKey:@"accountID"];
    if (!_active || !SLAFlag(plan,@"watchStarted") || [[[r objectForKey:@"attempts"] objectForKey:@"watchHandoff"] isEqual:@"failed"] || SLAFlag(r,@"needsRead") || [[r objectForKey:@"status"] isEqual:@"skipped"]) [result setObject:@(NO) forKey:@"watchAdmitted"];
    if ([[r objectForKey:@"status"] isEqual:@"skipped"] && SLAFlag(plan,@"watchAdmitted"))
        [result setObject:[r objectForKey:@"statusText"] ?: @"其他參與任務未完成，已跳過" forKey:@"reasonText"];
    if ([[[r objectForKey:@"attempts"] objectForKey:@"watchHandoff"] isEqual:@"failed"] && [[plan objectForKey:@"action"] isEqual:@"watch"]) {
        [result setObject:@"waiting" forKey:@"status"];
        [result setObject:@"官方觀看計時接續未確認，請從直播間福袋入口查看任務" forKey:@"statusText"];
    }
    if (SLAFlag(r,@"needsRead")) {
        [result setObject:@(NO) forKey:@"hasParticipated"];
        if (_active) {
            [result setObject:@"waiting" forKey:@"status"];
            if (![[r objectForKey:@"status"] isEqual:@"waiting"])
                [result setObject:@"正在重新確認本輪條件與參與狀態" forKey:@"statusText"];
        }
    }
    return result;
}
@end
