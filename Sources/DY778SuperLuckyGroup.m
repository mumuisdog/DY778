// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778SuperLuckyGroup.h"
#import "DY778SuperLuckyNative.h"
#import "DY778SuperLuckyOfficial.h"
#import "DY778SuperLuckyFollowScope.h"
#import "DY778LiveRoomContext.h"
#import "DY778LiveTools.h"
#import "DY778LiveOverlays.h"
#import "DY778LiveIdentity.h"
#import "DY778Core.h"
#import <objc/runtime.h>
#include <math.h>
#include <string.h>

static NSString *SLGComment(NSArray *conditions) {
    if (![conditions isKindOfClass:NSArray.class] || conditions.count!=1) return nil;
    NSDictionary *c=conditions.firstObject;
    if (![c isKindOfClass:NSDictionary.class] || ![[c objectForKey:@"type"] isEqual:@3]) return nil;
    NSString *text=[c objectForKey:@"content"];
    if (![text isKindOfClass:NSString.class] || !text.length || text.length>500 ||
        ![text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length) return nil;
    for (NSString *key in @[@"giftId",@"giftCount",@"needDiamondCount",@"minFansLevel"]) {
        id v=[c objectForKey:key]; if (![v isKindOfClass:NSNumber.class] || [v doubleValue]!=0) return nil;
    }
    for (NSString *key in @[@"description_p",@"remarks"]) {
        id raw=[c objectForKey:key]; if (raw && ![raw isKindOfClass:NSString.class]) return nil;
        NSString *metadata=[(raw ?: @"") stringByReplacingOccurrencesOfString:text withString:@""];

        for (NSString *word in @[@"购买",@"下单",@"支付",@"送礼",@"关注",@"粉丝",@"会员",@"消费",@"观看",@"订阅",@"等级",@"绑定",@"收藏",@"分享",@"入团"])
            if ([metadata containsString:word]) return nil;
    }
    return text;
}

static BOOL SLGCan(id object,NSString *name,const char *result,const char *args) {
    NSMethodSignature *s=[object methodSignatureForSelector:NSSelectorFromString(name)];
    if (!s || !strchr(result,*s.methodReturnType) || s.numberOfArguments!=strlen(args)+2) return NO;
    for (NSUInteger i=0;i<strlen(args);i++) if (*[s getArgumentTypeAtIndex:i+2]!=args[i]) return NO;
    return YES;
}
static NSString *SLGID(id value) {
    if ([value isKindOfClass:NSNumber.class]) {
        if (!strchr("sSiIlLqQ",*[value objCType])) return nil;
        value=[value stringValue];
    }
    if (![value isKindOfClass:NSString.class] || ![value length] || [value length]>32) return nil;
    BOOL positive=NO;
    for (NSUInteger i=0;i<[value length];i++) { unichar c=[value characterAtIndex:i]; if(c<'0' || c>'9') return nil; positive|=c!='0'; }
    return positive ? value : nil;
}
static NSDictionary *SLGBinding(id fragment) {
    id lottery=DY778Read(DY778Read(fragment,@"store"),@"currentLottery");
    NSString *account=DY778CurrentAccountID();
    NSString *room=SLGID(DY778Read(lottery,@"roomIdStr")) ?: SLGID(DY778Read(lottery,@"roomId"));
    NSString *activity=SLGID(DY778Read(lottery,@"lotteryIdStr")) ?: SLGID(DY778Read(lottery,@"lotteryId"));
    return account.length && room && activity ? @{@"account":account,@"room":room,@"activity":activity} : nil;
}
static char SLGPanelContextKey;
static IMP SLGOriginalPanel;
static void SLGPanelSet(id fragment,SEL cmd,id panel) {
    NSDictionary *binding=SLGBinding(fragment);
    ((void (*)(id,SEL,id))SLGOriginalPanel)(fragment,cmd,panel);
    if (panel) objc_setAssociatedObject(panel,&SLGPanelContextKey,binding,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static NSArray *SLGViews(UIView *root) {
    if (!root) return @[]; NSMutableArray *views=[NSMutableArray arrayWithObject:root];
    for (NSUInteger i=0;i<views.count && views.count<=512;i++) [views addObjectsFromArray:((UIView *)[views objectAtIndex:i]).subviews];
    return views.count<=512 ? views : @[];
}
static NSString *SLGText(UIView *root) {
    NSMutableArray *texts=[NSMutableArray new];
    for (UIView *v in SLGViews(root)) {
        BOOL visible=YES;
        for (UIView *p=v;p;p=p.superview) { if(p.hidden || p.alpha<.01) { visible=NO; break; } if(p==root) break; }
        if (!visible) continue;
        id value=DY778Read(v,@"text") ?: DY778Read(DY778Read(v,@"textRenderer"),@"attrStr") ?: v.accessibilityLabel;
        if ([value isKindOfClass:NSAttributedString.class]) value=[value string];
        if ([value isKindOfClass:NSString.class] && [value length]<2048) [texts addObject:value];
    }
    return [[[texts componentsJoinedByString:@" "] componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsJoinedByString:@""];
}
NSDictionary *DY778SLGroupTick(UIViewController *host,NSString *room,BOOL active,BOOL mayAct,DY778TaskTiming timing,double watched) {
    if (!active || !NSThread.isMainThread || !DY778Bool(@"superLucky.enabled") ||
        ![room isEqual:DY778LiveContextRoomID(host)] || !DY778LiveToolsOwnerIsCurrent(host,room) ||
        DY778LiveIdentityBlocksAutomationForRoom(room)) return nil;
    NSString *account=DY778CurrentAccountID(); if (!account.length) return nil;
    id fragment=DY778SLNativeGroupFragment(host,room); if (!fragment) return nil;
    NSDictionary *binding=SLGBinding(fragment);
    if (![account isEqual:[binding objectForKey:@"account"]] || ![room isEqual:[binding objectForKey:@"room"]]) return nil;
    id lottery=DY778Read(DY778Read(fragment,@"store"),@"currentLottery");
    NSString *identifier=[binding objectForKey:@"activity"];
    static NSMutableDictionary *ledger; static NSMutableArray *order;
    if (!ledger) { ledger=[NSMutableDictionary new]; order=[NSMutableArray new]; }
    NSString *key=[NSString stringWithFormat:@"%@/%@/%@",account,room,identifier];
    NSMutableDictionary *record=[ledger objectForKey:key]; double now=NSProcessInfo.processInfo.systemUptime;
    if (!record) {
        record=[@{@"created":@(now)} mutableCopy]; [ledger setObject:record forKey:key]; [order addObject:key];
        while (order.count>128) { [ledger removeObjectForKey:order.firstObject]; [order removeObjectAtIndex:0]; }
    }
    NSMutableArray *conditions=[NSMutableArray new]; id raw=DY778Read(lottery,@"conditionsArray");
    if ([raw isKindOfClass:NSArray.class] && [raw count]<=32) for (id condition in raw) {
        NSMutableDictionary *row=[NSMutableDictionary new];
        for (NSString *field in @[@"type",@"content",@"giftId",@"giftCount",@"needDiamondCount",@"minFansLevel"])
            [row setObject:DY778Read(condition,field) ?: NSNull.null forKey:field];
        for (NSString *field in @[@"description_p",@"remarks"]) { id v=DY778Read(condition,field); if(v) [row setObject:v forKey:field]; }
        [conditions addObject:row];
    }
    NSString *comment=SLGComment(conditions);
    id endValue=DY778Read(lottery,@"drawTime"),serverValue=DY778Read(lottery,@"currentTime");
    double end=[endValue isKindOfClass:NSNumber.class] ? [endValue doubleValue] : 0;
    double server=[serverValue isKindOfClass:NSNumber.class] ? [serverValue doubleValue] : 0;
    BOOL clock=isfinite(end) && isfinite(server) && server>1e9 && end>1e9 && end<1e11;
    if (clock && ![[record objectForKey:@"server"] isEqual:@(server)]) { [record setObject:@(server) forKey:@"server"]; [record setObject:@(now) forKey:@"sampleAt"]; }
    double remaining=clock ? MAX(0,end-server-MAX(0,now-[[record objectForKey:@"sampleAt"] doubleValue])) : 0;
    id panel=DY778Read(fragment,@"hybridLotteryPanel");
    BOOL bound=[binding isEqual:objc_getAssociatedObject(panel,&SLGPanelContextKey)];
    UIView *page=bound ? ([panel isKindOfClass:UIView.class] ? panel : DY778Read(panel,@"kitView") ?: DY778Read(panel,@"viewIfLoaded")) : nil;
    if (![page isKindOfClass:UIView.class] || !page.window || !host.viewIfLoaded.window ||
        page.window.windowScene!=host.viewIfLoaded.window.windowScene) page=nil;
    NSString *text=SLGText(page);
    BOOL joined=[[record objectForKey:@"joined"] boolValue] || (SLGCan(fragment,@"userHasParticipatedCurrentVote","Bc","") &&
        ((BOOL (*)(id,SEL))objc_msgSend)(fragment,NSSelectorFromString(@"userHasParticipatedCurrentVote")));
    joined=joined || (page && [text containsString:@"参与成功等待开奖"]);
    NSString *status=joined ? @"joined" : @"waiting",*message=joined ? @"團購福袋已參與，請留在直播間等待開獎" : @"正在讀取團購福袋條件";
    if (!joined && clock && remaining<=2) { status=@"skipped"; message=@"團購福袋抽獎剩餘時間不足，請等待下一輪"; }
    else if (!joined && !comment) { status=conditions.count ? @"skipped" : @"waiting"; message=conditions.count ? @"團購福袋含未確認的附加條件，已跳過" : @"團購福袋完整條件尚未同步，等待官方資料"; }
    else if (!joined && !clock) message=@"等待官方同步團購開獎時間";

    if (!joined && ![status isEqual:@"skipped"] && ![[record objectForKey:@"sent"] boolValue] &&
        DY778TaskWait(timing,clock ? remaining : -1,watched)>0) {
        mayAct=NO; message=@"等待設定的自動參與時間";
    }
    if (!joined && ![status isEqual:@"skipped"] && mayAct) {
        double delay=MAX(0,MIN(5,DY778Number(@"superLucky.delay")));
        BOOL verifyAgain=[[record objectForKey:@"sent"] boolValue] && ![record objectForKey:@"verifyOpened"] &&
            now-[[record objectForKey:@"sentAt"] doubleValue]>=1;
        if (!page && ((![[record objectForKey:@"sent"] boolValue] && ![record objectForKey:@"opened"]) || verifyAgain) && !host.presentedViewController &&
            !DY778LiveAssistantPresentationBlocksAutomation(host) && SLGCan(fragment,@"lotteryItemClick","v","")) {
            [record setObject:@YES forKey:verifyAgain ? @"verifyOpened" : @"opened"];
            ((void (*)(id,SEL))objc_msgSend)(fragment,NSSelectorFromString(@"lotteryItemClick"));
            message=verifyAgain ? @"正在查看官方團購參與結果" : @"正在載入官方團購福袋任務";
        } else if (page && comment && clock && remaining>delay+2 && ![[record objectForKey:@"sent"] boolValue] &&
            now-[[record objectForKey:@"created"] doubleValue]>=delay) {
            NSString *clean=[[comment componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsJoinedByString:@""];
            if ([text containsString:clean] && [text containsString:@"参与任务"] && [text containsString:@"发送评论参与抽奖"]) {
                [record setObject:@YES forKey:@"sent"];
                id previous=DY778SLPushTaskContext(DY778SLNativeTaskContext(host,room,account));

                BOOL delivered=NO;
                @try { delivered=DY778SLOPerformBoundTask(page,host,room,@"发送评论 参与抽奖"); }
                @finally { DY778SLRestoreTaskContext(previous); }
                if (!delivered) { [record removeObjectForKey:@"sent"]; message=@"團購參與按鈕尚不可操作，等待頁面就緒"; }
                else { [record setObject:@(now) forKey:@"sentAt"]; message=@"評論操作已提交，等待官方確認參與"; }
            }
        }
    }
    if (!joined && [[record objectForKey:@"sent"] boolValue] && ![status isEqual:@"skipped"])
        message=@"評論操作已提交，等待官方確認參與；不會重複傳送";
    if (joined) [record setObject:@YES forKey:@"joined"];
    NSMutableDictionary *state=[@{@"accountID":account,@"roomID":room,@"activityID":[@"group:" stringByAppendingString:identifier],
        @"title":@"團購福袋",@"kind":@"group",@"status":status,@"statusText":message,@"reasonText":message,
        @"hasParticipated":@(joined),@"detail":@{},@"tasks":comment ? @[@{@"desc":[@"傳送評論：" stringByAppendingString:comment],@"fulfilled":@(joined)}] : @[]} mutableCopy];
    if (clock) [state setObject:@(remaining) forKey:@"remainingSeconds"];
    return state;
}
void DY778InstallSLGroupHooks(void) {
    if (SLGOriginalPanel) return;
    Class cls=NSClassFromString(@"IESLiveLotteryFragment"); SEL sel=NSSelectorFromString(@"setHybridLotteryPanel:");
    Method m=class_getInstanceMethod(cls,sel); BOOL ok=NO;
    if (m) {
        NSMethodSignature *s=[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(m)];
        ok=*s.methodReturnType=='v' && s.numberOfArguments==3 && *[s getArgumentTypeAtIndex:2]=='@' &&
            DY778Hook(cls,sel,(IMP)SLGPanelSet,&SLGOriginalPanel);
    }
    DY778RecordHook(@"超級福袋 / 團購官方頁面綁定",ok);
}
