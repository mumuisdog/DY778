// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778ListClear.h"
#import "DY778ListClearPolicy.h"
#import "DY778Core.h"
#import "DY778ListNative.h"
#import "DY778ListFolders.h"
#import "DY778FollowClear.h"
#import <QuartzCore/QuartzCore.h>

NSNotificationName const DY778ListClearChangedNotification = @"DY778ListClearChanged";

static NSString *const DY778ListClearEnabledKey = @"listClear.enabled";
static NSString *const DY778ListClearScopeKey = @"DY778.ListClear.Receipt";
static const char DY778ListClearGestureKey;
static BOOL DY778ListClearGetReady, DY778ListClearPostReady, DY778ListClearCellReady, DY778ListClearLegacyReady, DY778ListClearReloadReady;
typedef NS_ENUM(NSUInteger, DY778ListKind) { DY778ListRecommendations, DY778ListCollections, DY778ListLikes };

@interface NSObject (DY778ListClearNativeInitialization)
- (instancetype)initWithUserID:(NSString *)userID;
- (instancetype)initWithSecUserID:(NSString *)secUserID;
- (instancetype)initWithCollectsId:(NSNumber *)identifier withCollectsName:(NSString *)name;
@end

static NSString *DY778ListClearName(DY778ListKind kind) { return @[@"推薦", @"收藏", @"喜歡"][kind]; }
static NSString *DY778ListClearResponseClass(DY778ListKind kind) {
    return @[@"AWEFamiliarRecommendBatchDeleteResponseModel", @"AWEFavoriteCancelMultiFavoriteResponseModel", @"AWEUserLikesCancelMultiLikeResponseModel"][kind];
}
static BOOL DY778ListClearMethod(id object, SEL selector, char result, NSUInteger arguments) {
    if (!object || !selector) return NO;
    Method method = class_getInstanceMethod(object_getClass(object), selector);
    if (!method || method_getNumberOfArguments(method) != arguments) return NO;
    NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)];
    return signature && signature.methodReturnType[0] == result;
}
static BOOL DY778ListClearObjectArguments(id object, SEL selector, NSUInteger arguments) {
    if (!DY778ListClearMethod(object, selector, 'v', arguments)) return NO;
    Method method = class_getInstanceMethod(object_getClass(object), selector);
    NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)];
    if (!signature) return NO;
    for (NSUInteger index = 2; index < arguments; index++) if ([signature getArgumentTypeAtIndex:index][0] != '@') return NO;
    return YES;
}
static void DY778ListClearCallVoid(id object, NSString *name) {
    SEL selector = NSSelectorFromString(name);
    if (!DY778ListClearMethod(object, selector, 'v', 2)) return;
    @try { ((void (*)(id, SEL))objc_msgSend)(object, selector); } @catch (__unused NSException *exception) {}
}
static void DY778ListClearCancel(id object) {
    SEL selector = NSSelectorFromString(@"cancel");
    if (DY778ListClearMethod(object, selector, 'v', 2)) DY778ListClearCallVoid(object, @"cancel");
}
static NSString *DY778ListClearID(id value) {
    NSString *identifier = DY778Identifier(value);
    if (!identifier.length || [identifier isEqualToString:@"0"]) return nil;
    NSCharacterSet *invalid = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    return [identifier rangeOfCharacterFromSet:invalid].location == NSNotFound ? identifier : nil;
}
static NSSet<NSString *> *DY778ListClearIDs(id value, BOOL allowDelimited) {
    if (allowDelimited && [value isKindOfClass:NSString.class]) {
        NSData *data = [value dataUsingEncoding:NSUTF8StringEncoding];
        id decoded = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        value = [decoded isKindOfClass:NSArray.class] ? decoded : [value componentsSeparatedByString:@","];
    }
    if (![value isKindOfClass:NSArray.class]) return nil;
    NSMutableSet *result = [NSMutableSet set];
    for (id element in value) {
        if (allowDelimited && [element isKindOfClass:NSString.class] && ![element length]) continue;
        NSString *identifier = DY778ListClearID(element);
        if (!identifier || [result containsObject:identifier]) return nil;
        [result addObject:identifier];
    }
    return result;
}

@interface DY778ListClearReceipt : NSObject
@property(nonatomic) DY778ListKind kind;
@property(nonatomic, copy) NSSet<NSString *> *expectedIDs;
@property(nonatomic, copy) NSSet<NSString *> *failedIDs;
@property(nonatomic, copy) BOOL (^current)(void);
@property(nonatomic, strong) id task;
@property(nonatomic) BOOL intercepted, submitted, received, verified;
@property(nonatomic, copy) NSString *failureReason;
@end
@implementation DY778ListClearReceipt
@end

typedef id (*DY778ListClearNetworkIMP)(id, SEL, id, id, Class, id);
static DY778ListClearNetworkIMP DY778ListClearOriginalGet, DY778ListClearOriginalPost;
static id DY778ListClearNetwork(DY778ListClearNetworkIMP original, id object, SEL command,
                               id URL, id parameters, Class modelClass, id completion) {
    DY778ListClearReceipt *receipt = NSThread.currentThread.threadDictionary[DY778ListClearScopeKey];
    if (![receipt isKindOfClass:DY778ListClearReceipt.class]) return original(object, command, URL, parameters, modelClass, completion);
    if (receipt.intercepted) return nil;
    receipt.intercepted = YES;
    if (!completion) { receipt.failureReason = @"取消回呼不可用，尚未提交"; return nil; }
    NSString *urlText = [URL isKindOfClass:NSString.class] ? URL : ([URL isKindOfClass:NSURL.class] ? [URL absoluteString] : nil);
    NSString *path = urlText ? [NSURLComponents componentsWithString:urlText].percentEncodedPath : nil;
    BOOL methodMatches = command == NSSelectorFromString(receipt.kind == DY778ListRecommendations ?
        @"postWithURLString:params:modelClass:completion:" : @"getWithURLString:params:modelClass:completion:");
    BOOL routeMatches = DY778ListClearMatchesPath(path.UTF8String, (unsigned int)receipt.kind);
    BOOL modelMatches = modelClass && modelClass == NSClassFromString(DY778ListClearResponseClass(receipt.kind));
    NSString *idsKey = receipt.kind == DY778ListRecommendations ? @"item_id_list" : @"aweme_ids";
    NSSet *requestIDs = [parameters isKindOfClass:NSDictionary.class] ? DY778ListClearIDs(parameters[idsKey], YES) : nil;
    BOOL requestMatches = methodMatches && routeMatches && modelMatches && [requestIDs isEqualToSet:receipt.expectedIDs];
    void (^hostCompletion)(id, NSError *) = [completion copy];
    void (^wrapped)(id, NSError *) = ^(id response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (receipt.received || !receipt.current || !receipt.current()) return;
            receipt.received = YES; receipt.task = nil;
            NSString *failedKey = receipt.kind == DY778ListRecommendations ? @"failItemIds" : @"fatalIds";
            id status = DY778Read(response, @"statusCode");
            id failed = DY778Read(response, failedKey);
            BOOL schema = modelMatches && response && [response isKindOfClass:modelClass] &&
                [response respondsToSelector:NSSelectorFromString(failedKey)];
            NSSet *failedIDs = failed ? DY778ListClearIDs(failed, NO) : [NSSet set];
            receipt.verified = DY778ListClearVerifiedReceipt(receipt.submitted, requestMatches, schema,
                [status isKindOfClass:NSNumber.class], [status respondsToSelector:@selector(longLongValue)] ? [status longLongValue] : -1,
                error != nil, failedIDs != nil, [failedIDs isSubsetOfSet:receipt.expectedIDs]);
            receipt.failedIDs = failedIDs ?: [NSSet set];
            @try { hostCompletion(response, error); } @catch (__unused NSException *exception) {}
        });
    };
    if (!requestMatches || !receipt.current || !receipt.current()) {
        receipt.failureReason = @"請求核對未通過，尚未提交本批";
        wrapped(nil, [NSError errorWithDomain:@"DY778.ListClear" code:1 userInfo:nil]); return nil;
    }
    receipt.submitted = YES;
    id task = original(object, command, URL, parameters, modelClass, wrapped);
    receipt.task = task; return task;
}
static id DY778ListClearGet(id object, SEL command, id URL, id parameters, Class modelClass, id completion) {
    return DY778ListClearNetwork(DY778ListClearOriginalGet, object, command, URL, parameters, modelClass, completion);
}
static id DY778ListClearPost(id object, SEL command, id URL, id parameters, Class modelClass, id completion) {
    return DY778ListClearNetwork(DY778ListClearOriginalPost, object, command, URL, parameters, modelClass, completion);
}

static BOOL DY778ListClearVerificationVisible(void) {
    Class cls = NSClassFromString(@"BDTuringVerifyView"); if (!cls) return NO;
    NSMutableArray *pending = [NSMutableArray new];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] || scene.activationState == UISceneActivationStateBackground) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) if (!window.hidden && window.alpha > .01) [pending addObject:window];
    }
    NSUInteger budget = 1500;
    while (pending.count && budget--) {
        UIView *view = pending.lastObject; [pending removeLastObject];
        if (view.hidden || view.alpha < .01) continue;
        if ([view isKindOfClass:cls] && view.window && !CGRectIsEmpty(view.bounds) && [DY778Read(view,@"isShow") boolValue]) return YES;
        [pending addObjectsFromArray:view.subviews];
    }
    return NO;
}

@interface DY778ListClearJob : NSObject <UIGestureRecognizerDelegate> {
    DY778ListClearState _state;
}
@property(nonatomic, readonly) BOOL active;
@property(nonatomic) DY778ListKind kind;
@property(nonatomic, copy) NSString *account;
@property(nonatomic, strong) id user;
@property(nonatomic, strong) id dataController;
@property(nonatomic, strong) NSMutableArray *snapshot;
@property(nonatomic, strong) NSMutableSet<NSString *> *seenIDs;
@property(nonatomic, strong) NSMutableSet<NSString *> *seenCursors;
@property(nonatomic, strong) DY778ListClearReceipt *receipt;
@property(nonatomic, weak) UIViewController *owner;
@property(nonatomic, weak) UIViewController *mergedContainer;
@property(nonatomic, copy) NSString *toastToken;
@property(nonatomic, strong) NSTimer *monitor;
@property(nonatomic) BOOL hasUnavailableItems;
@property(nonatomic) NSUInteger readLimit;
@property(nonatomic) BOOL reverseOrder, nextFirst, slowed, verificationVisible;
@property(nonatomic) NSTimeInterval nextStepAt, requestStartedAt, timeoutAt;
@property(nonatomic, copy) NSString *pauseReason;
@property(nonatomic, copy) NSDictionary *readCheckpoint;
@property(nonatomic, strong) id folder, folderReader;
@property(nonatomic, strong) DY778ListNativeRequest *folderRequest;
@property(nonatomic) BOOL fromSettings, collectionSelection, classificationReady;
@property(nonatomic) DY778ListCollectionScope collectionScope;
@property(nonatomic, strong) NSMutableSet<NSString *> *classifiedIDs;
@property(nonatomic, copy) NSArray *folders, *selectedFolderIDs, *readModelsCheckpoint;
@property(nonatomic) NSUInteger folderIndex;
@property(nonatomic) NSUInteger readRetryCount;
@property(nonatomic, copy) NSString *taskID, *progressMessage;
- (BOOL)prepareFolderReader;
- (void)completeReadScope;
- (void)readClassificationItems:(NSArray *)items disabled:(id)disabled more:(NSNumber *)more cursor:(NSString *)cursor;
- (void)chooseKind:(DY778ListKind)kind user:(id)user owner:(UIViewController *)owner merged:(UIViewController *)merged settings:(BOOL)settings folder:(id)folder;
- (void)beginRemoval;
- (void)tick;
- (void)showTaskFrom:(UIViewController *)source;
- (void)confirmKind:(DY778ListKind)kind user:(id)user owner:(UIViewController *)owner merged:(UIViewController *)merged limit:(NSUInteger)limit;
- (void)resumeReading;
+ (instancetype)shared;
- (void)longPress:(UILongPressGestureRecognizer *)gesture;
- (void)startKind:(DY778ListKind)kind user:(id)user owner:(UIViewController *)owner mergedContainer:(UIViewController *)mergedContainer;
- (void)stop:(NSString *)reason;
- (void)updateProgress;
- (void)updateProgressBeginning:(BOOL)beginning;
- (void)settingsChanged;
@end

static BOOL DY778ListClearHostClass(id object, NSString *name) {
    Class cls = NSClassFromString(name); return object && cls && [object isKindOfClass:cls];
}
static BOOL DY778ListClearOwnProfile(UIViewController *owner, NSString *account, id *userOut) {
    if (!owner || !account.length) return NO;
    BOOL home = DY778ListClearHostClass(owner, @"AWEUserHomeViewControllerV2");
    BOOL detail = DY778ListClearHostClass(owner, @"AWEUserDetailViewControllerV2");
    if (!home && !detail) return NO;
    id user = DY778Read(owner, @"userForTabVC") ?: DY778Read(owner, @"userModel") ?: DY778Read(owner, @"user");
    BOOL sameAccount = [DY778Identifier(DY778Read(user, @"userID")) isEqualToString:account];
    if (!DY778ListClearEligibleProfile(home, detail, [DY778Read(owner, @"isCurrentUserProfilePage") boolValue],
                                      [DY778Read(owner, @"isCurrentUser") boolValue], sameAccount)) return NO;
    if (userOut) *userOut = user;
    return YES;
}
static BOOL DY778ListClearProfileVisible(UIViewController *owner) {
    if (!owner.isViewLoaded || !owner.view.window || owner.view.window != DY778ActiveWindow()) return NO;
    id appeared = DY778Read(owner, @"isViewDidAppear");
    if ([appeared isKindOfClass:NSNumber.class] && ![appeared boolValue]) return NO;
    UIView *view = owner.view;
    for (NSUInteger depth = 0; view && depth < 48; depth++, view = view.superview)
        if (view.hidden || view.alpha < .01) return NO;
    UIViewController *parent = owner;
    for (NSUInteger depth = 0; parent && depth < 24; depth++, parent = parent.parentViewController) {
        if (parent.isBeingDismissed || parent.isMovingFromParentViewController) return NO;
        UIViewController *presented = parent.presentedViewController;
        if (presented && !presented.isBeingDismissed) return NO;
        if ([parent isKindOfClass:UINavigationController.class]) {
            UIViewController *visible = ((UINavigationController *)parent).visibleViewController;
            if (visible && visible != owner && ![owner.view isDescendantOfView:visible.view]) return NO;
        }
    }
    return YES;
}
static DY778ListClearMergedTab DY778ListClearMergedTabInfo(id model) {
    DY778ListClearMergedTab tab = {.childTabType = -1, .providerTabType = -1, .providerKind = -1};
    if (!DY778ListClearHostClass(model, @"AWEProfileMergedTabItemModel")) return tab;
    id title = DY778Read(model, @"title"), childType = DY778Read(model, @"childTabType");
    id provider = DY778Read(model, @"provider"), providerType = DY778Read(provider, @"tabType");
    if ([title isKindOfClass:NSString.class]) tab.title = [title UTF8String];
    if (![childType isKindOfClass:NSNumber.class] || ![providerType isKindOfClass:NSNumber.class]) return tab;
    tab.childTabType = [childType longLongValue]; tab.providerTabType = [providerType longLongValue];
    if (DY778ListClearHostClass(provider, @"AWELikeMergedTabProvider")) tab.providerKind = DY778ListLikes;
    else if (DY778ListClearHostClass(provider, @"AWEFamiliarRecommendMergedTabProvider")) tab.providerKind = DY778ListRecommendations;
    return tab;
}
static NSArray *DY778ListClearMergedItems(id container) {
    NSArray *items = DY778Read(container, @"tabItems");
    if (![items isKindOfClass:NSArray.class] || !items.count) items = DY778Read(container, @"modelsArray");
    return [items isKindOfClass:NSArray.class] && items.count && items.count <= DY778_LIST_CLEAR_MAX_MERGED_TABS ? [items copy] : nil;
}
static UIViewController *DY778ListClearProfileForObject(id source);
static void DY778ListClearRefreshProfile(UIViewController *owner, UIViewController *mergedContainer, DY778ListKind kind, NSString *account) {
    if (![account isEqualToString:DY778CurrentAccountID()] || !DY778ListClearOwnProfile(owner, account, NULL) ||
        !DY778ListClearProfileVisible(owner) || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    DY778ListClearCallVoid(owner, DY778ListClearHostClass(owner, @"AWEUserHomeViewControllerV2") ? @"refreshData" : @"refreshUserData");
    SEL tabSelector = NSSelectorFromString(@"tabVCForType:");
    NSMutableArray<UIViewController *> *queue = [NSMutableArray array];
    if (DY778ListClearHostClass(mergedContainer, @"AWEProfileMergedTabContainerViewController") &&
        DY778ListClearProfileForObject(mergedContainer) == owner) [queue addObject:mergedContainer];
    if (DY778ListClearMethod(owner, tabSelector, '@', 3)) {
        NSMethodSignature *signature = [owner methodSignatureForSelector:tabSelector];
        if (signature && [signature getArgumentTypeAtIndex:2][0] == 'q') {
            NSArray *types = kind == DY778ListRecommendations ? @[@33, @2] : @[@((long long[]){33, 16, 2}[kind])];
            for (NSNumber *type in types) {
                @try {
                    id root = ((id (*)(id, SEL, long long))objc_msgSend)(owner, tabSelector, type.longLongValue);
                    if ([root isKindOfClass:UIViewController.class]) [queue addObject:root];
                } @catch (__unused NSException *exception) {}
            }
        }
    }
    NSHashTable *seen = [NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];
    NSString *expectedClass = @[@"AWEFamiliarRecommendWorkViewController", @"AWEFavoriteViewController", @"AWELikeWorkViewController"][kind];
    for (NSUInteger index = 0; index < queue.count && index < 32; index++) {
        UIViewController *controller = queue[index];
        if ([seen containsObject:controller]) continue;
        [seen addObject:controller];
        BOOL expected = DY778ListClearHostClass(controller, expectedClass) ||
            (kind == DY778ListLikes && DY778ListClearHostClass(controller, @"AWELikeWorkViewControllerV2"));
        if (controller.isViewLoaded && expected)
            DY778ListClearCallVoid(controller, kind == DY778ListRecommendations ? @"refreshDataIfNeed" : @"refreshData");
        if (DY778ListClearHostClass(controller, @"AWEProfileMergedTabContainerViewController")) {
            for (id model in DY778ListClearMergedItems(controller)) {
                if (DY778ListClearKindForMergedTab(DY778ListClearMergedTabInfo(model)) != (int)kind) continue;
                id child = DY778Read(DY778Read(model, @"provider"), kind == DY778ListLikes ? @"likeVC" : @"recommendVC");
                if ([child isKindOfClass:UIViewController.class] && queue.count < 32) [queue addObject:child];
            }
        }
        if (DY778ListClearHostClass(controller, @"AWEProfileTabContainerViewController")) {
            id base = DY778Read(controller, @"baseVC");
            if ([base isKindOfClass:UIViewController.class] && queue.count < 32) [queue addObject:base];
        }
        for (UIViewController *child in controller.childViewControllers) if (queue.count < 32) [queue addObject:child];
    }
}
static BOOL DY778ListClearProfileLink(id object) {
    return [object isKindOfClass:UIViewController.class] ||
        DY778ListClearHostClass(object, @"AWEUserHomeBaseComponent") ||
        DY778ListClearHostClass(object, @"AWEUserDetailBaseComponent") ||
        DY778ListClearHostClass(object, @"AWEProfileBaseHeaderSectionController") ||
        DY778ListClearHostClass(object, @"AWEProfileMergedTabProviderContext");
}
static NSArray *DY778ListClearProfileLinks(id source) {
    NSMutableArray *queue = [NSMutableArray array];
    if (DY778ListClearProfileLink(source)) [queue addObject:source];
    UIView *view = [source isKindOfClass:UIView.class] ? source : nil;
    UIResponder *responder = view;
    for (NSUInteger depth = 0; responder && depth < 40; depth++, responder = responder.nextResponder)
        if ([responder isKindOfClass:UIViewController.class]) [queue addObject:responder];
    UIView *ancestor = view;
    for (NSUInteger depth = 0; ancestor && depth < 20; depth++, ancestor = ancestor.superview) {
        if (!DY778ListClearHostClass(ancestor, @"AWEProfileBaseHeaderCell")) continue;
        id delegate = DY778Read(ancestor, @"delegate"); if (DY778ListClearProfileLink(delegate)) [queue addObject:delegate]; break;
    }
    NSHashTable *visited = [NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];
    NSMutableArray *links = [NSMutableArray array];
    for (NSUInteger index = 0; index < queue.count && index < 48; index++) {
        id object = queue[index]; if ([visited containsObject:object]) continue; [visited addObject:object];
        [links addObject:object];
        for (NSString *key in @[@"parentViewController", @"delegate", @"dataSource", @"container", @"baseVC", @"viewController", @"providerContext"]) {
            id linked = DY778Read(object, key);
            if (DY778ListClearProfileLink(linked) && ![visited containsObject:linked] &&
                [queue indexOfObjectIdenticalTo:linked] == NSNotFound && queue.count < 48) [queue addObject:linked];
        }
    }
    return links;
}
static UIViewController *DY778ListClearProfileForObject(id source) {
    NSString *account = DY778CurrentAccountID();
    for (id object in DY778ListClearProfileLinks(source))
        if ([object isKindOfClass:UIViewController.class] && DY778ListClearOwnProfile(object, account, NULL)) return object;
    return nil;
}
static NSString *DY778ListClearSegmentTitle(id item, id model) {
    NSString *title = DY778Read(model, @"title");
    NSString *displayed = [item isKindOfClass:UIButton.class] ? [(UIButton *)item titleForState:UIControlStateNormal] : DY778Read(item, @"titleText");
    return [title isKindOfClass:NSString.class] && [displayed isKindOfClass:NSString.class] &&
        [title isEqualToString:displayed] && DY778ListClearKindForMergedTitle(title.UTF8String) >= 0 ? title : nil;
}
static UIViewController *DY778ListClearMergedContainerForHost(UIView *host) {
    BOOL header = DY778ListClearHostClass(host, @"AWEProfileBaseHeaderCell");
    if (!header && !DY778ListClearHostClass(host, @"AWERLSegmentView")) return nil;
    UIViewController *container = nil;
    for (id linked in DY778ListClearProfileLinks(host)) {
        if (!DY778ListClearHostClass(linked, @"AWEProfileMergedTabContainerViewController")) continue;
        UIViewController *candidate = linked;
        BOOL ownsHost = header ? DY778Read(DY778Read(DY778Read(candidate, @"baseVC"), @"headerSectionController"), @"currentCell") == host :
            candidate.isViewLoaded && [host isDescendantOfView:candidate.view];
        if (!ownsHost) continue;
        if (container && container != candidate) return nil;
        container = candidate;
    }
    return container;
}
static BOOL DY778ListClearMergedLikeSegment(UIView *host, UIView *item, UIViewController *container,
                                          UIViewController *owner, DY778ListKind *kindOut) {
    BOOL legacy = DY778ListClearHostClass(host, @"AWERLSegmentView") && DY778ListClearHostClass(item, @"AWERLSegmentItemView");
    BOOL header = DY778ListClearHostClass(host, @"AWEProfileBaseHeaderCell") && DY778ListClearHostClass(item, @"AWEProfileBaseHeaderSegmentCell");
    if (!legacy && !header) return NO;
    if (!container || DY778ListClearProfileForObject(container) != owner) return NO;
    id model = nil;
    if (legacy) {
        NSArray *views = DY778Read(host, @"itemViews"), *models = DY778Read(host, @"itemModels");
        if (![views isKindOfClass:NSArray.class] || ![models isKindOfClass:NSArray.class] ||
            views.count != models.count || !views.count || views.count > DY778_LIST_CLEAR_MAX_MERGED_TABS) return NO;
        NSUInteger index = [views indexOfObjectIdenticalTo:item];
        NSNumber *nativeIndex = DY778Read(item, @"data");
        if (index == NSNotFound || ![nativeIndex isKindOfClass:NSNumber.class] ||
            nativeIndex.longLongValue < 0 || nativeIndex.unsignedIntegerValue != index) return NO;
        model = models[index];
    } else {
        UICollectionView *collection = DY778Read(host, @"collectionView");
        NSArray *models = DY778Read(DY778Read(host, @"context"), @"tabItemsArray");
        if (![collection isKindOfClass:UICollectionView.class] || ![models isKindOfClass:NSArray.class] ||
            !models.count || models.count > DY778_LIST_CLEAR_MAX_MERGED_TABS) return NO;
        NSIndexPath *path = [collection indexPathForCell:(UICollectionViewCell *)item];
        if (!path || path.section != 0 || path.item < 0 || (NSUInteger)path.item >= models.count ||
            [collection cellForItemAtIndexPath:path] != item) return NO;
        model = models[(NSUInteger)path.item];
    }
    NSString *title = DY778ListClearSegmentTitle(item, model);
    NSArray *mergedItems = DY778ListClearMergedItems(container);
    NSUInteger count = mergedItems.count;
    if (!title || !count || count > DY778_LIST_CLEAR_MAX_MERGED_TABS) return NO;
    DY778ListClearMergedTab tabs[DY778_LIST_CLEAR_MAX_MERGED_TABS] = {0};
    for (NSUInteger index = 0; index < count; index++) tabs[index] = DY778ListClearMergedTabInfo(mergedItems[index]);
    int match = DY778ListClearMergedTabIndex(title.UTF8String, tabs, count);
    if (match < 0 || (header && mergedItems[(NSUInteger)match] != model)) return NO;
    if (kindOut) *kindOut = (DY778ListKind)DY778ListClearKindForMergedTab(tabs[match]);
    return YES;
}
static BOOL DY778ListClearTargetForView(UIView *view, UIViewController **ownerOut, DY778ListKind *kindOut, id *userOut,
                                      UIViewController **mergedOut) {
    if (mergedOut) *mergedOut = nil;
    if (!view) return NO;
    UIViewController *owner = DY778ListClearProfileForObject(view); id user = nil;
    if (!DY778ListClearOwnProfile(owner, DY778CurrentAccountID(), &user)) return NO;
    UIView *host = view.superview;
    for (NSUInteger depth = 0; host && depth < 20; depth++, host = host.superview)
        if (DY778ListClearHostClass(host, @"AWERLSegmentView") || DY778ListClearHostClass(host, @"AWEProfileBaseHeaderCell")) break;
    UIViewController *mergedContainer = DY778ListClearMergedContainerForHost(host);
    if (mergedContainer) {
        DY778ListKind mergedKind;
        if (!DY778ListClearMergedLikeSegment(host, view, mergedContainer, owner, &mergedKind)) return NO;
        if (ownerOut) *ownerOut = owner; if (kindOut) *kindOut = mergedKind; if (userOut) *userOut = user;
        if (mergedOut) *mergedOut = mergedContainer;
        return YES;
    }
    id mainContainer = DY778Read(owner, @"tabListViewController") ?: DY778Read(owner, @"tabListVC");
    id helper = DY778Read(owner, @"tabHelper");
    NSArray *profileModels = DY778Read(helper, @"tabArray");
    if (![profileModels isKindOfClass:NSArray.class] || !profileModels.count) return NO;
    NSUInteger index = NSNotFound, viewCount = 0; BOOL primary = NO;
    if (DY778ListClearHostClass(host, @"AWERLSegmentView")) {
        if (!DY778ListClearHostClass(view, @"AWERLSegmentItemView")) return NO;
        id primarySegment = DY778Read(mainContainer, @"segmentView");
        id homeSegment = DY778Read(DY778Read(owner, @"segmentHomeComponent"), @"segmentView");
        id orchestratedSegment = DY778Read(DY778Read(owner, @"uiComponent"), @"segmentView");
        primary = host == primarySegment || host == homeSegment || host == orchestratedSegment;
        NSArray *views = DY778Read(host, @"itemViews"); NSArray *models = DY778Read(host, @"itemModels");
        id nativeIndex = DY778Read(view, @"data");
        if (![views isKindOfClass:NSArray.class] || ![models isKindOfClass:NSArray.class] ||
            ![nativeIndex isKindOfClass:NSNumber.class] || [nativeIndex longLongValue] < 0) return NO;
        index = [nativeIndex unsignedIntegerValue]; viewCount = views.count;
        if (index >= views.count || index >= models.count || views[index] != view) return NO;
    } else if (DY778ListClearHostClass(host, @"AWEProfileBaseHeaderCell")) {
        if (![view isKindOfClass:UICollectionViewCell.class] || !DY778ListClearHostClass(mainContainer, @"AWEProfileTabContainerViewController")) return NO;
        id header = DY778Read(DY778Read(DY778Read(mainContainer, @"baseVC"), @"headerSectionController"), @"currentCell");
        primary = header == host;
        UICollectionView *collection = DY778Read(host, @"collectionView");
        if (![collection isKindOfClass:UICollectionView.class]) return NO;
        NSIndexPath *path = [collection indexPathForCell:(UICollectionViewCell *)view];
        NSArray *models = DY778Read(DY778Read(host, @"context"), @"tabItemsArray");
        if (!path || path.section != 0 || ![models isKindOfClass:NSArray.class]) return NO;
        index = (NSUInteger)path.item; viewCount = models.count;
    }
    if (!DY778ListClearPrimaryTabIndex(primary, index, viewCount, profileModels.count)) return NO;
    id type = DY778Read(profileModels[index], @"profileTabType");
    if (![type isKindOfClass:NSNumber.class]) return NO;
    SEL typeSelector = NSSelectorFromString(@"tabTypeAtIndex:");
    if (!DY778ListClearMethod(helper, typeSelector, 'q', 3)) return NO;
    NSMethodSignature *signature = [helper methodSignatureForSelector:typeSelector];
    if (!signature || [signature getArgumentTypeAtIndex:2][0] != 'q') return NO;
    long long nativeType;
    @try { nativeType = ((long long (*)(id, SEL, long long))objc_msgSend)(helper, typeSelector, (long long)index); }
    @catch (__unused NSException *exception) { return NO; }
    if (nativeType != [type longLongValue]) return NO;
    int kind = DY778ListClearKindForProfileTab(nativeType); if (kind < 0) return NO;
    if (ownerOut) *ownerOut = owner; if (kindOut) *kindOut = (DY778ListKind)kind; if (userOut) *userOut = user;
    return YES;
}
@implementation DY778ListClearJob
+ (instancetype)shared {
    static DY778ListClearJob *job; static dispatch_once_t once;
    dispatch_once(&once, ^{
        job = [DY778ListClearJob new];
        [NSNotificationCenter.defaultCenter addObserver:job selector:@selector(settingsChanged) name:DY778PreferencesChangedNotification object:nil];
        [NSNotificationCenter.defaultCenter addObserver:job selector:@selector(background) name:UIApplicationDidEnterBackgroundNotification object:nil];
    }); return job;
}
- (BOOL)active { return _state.active; }
- (void)background { [self stop:@"已切到背景，清理已停止"]; }
- (void)settingsChanged {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(), ^{ [self settingsChanged]; }); return; }
    if (!DY778Bool(DY778ListClearEnabledKey)) [self stop:@"功能已關閉，清理已停止"];
}
- (BOOL)current {
    if (!_state.active) return NO;
    if (!DY778Bool(DY778ListClearEnabledKey)) { [self stop:@"功能已關閉，清理已停止"]; return NO; }
    if (![self.account isEqualToString:DY778CurrentAccountID()] || ![DY778Identifier(DY778Read(self.user,@"userID")) isEqualToString:self.account]) {
        [self stop:@"帳號已變化，清理已停止"]; return NO;
    }
    if (UIApplication.sharedApplication.applicationState == UIApplicationStateBackground) { [self background]; return NO; }
    return YES;
}
- (void)updateProgress {
    [self updateProgressBeginning:NO];
}
- (void)updateProgressBeginning:(BOOL)beginning {
    if (!_state.active || !self.toastToken.length) return;
    NSString *name = DY778ListClearName(self.kind);
    NSString *text = _state.removing ? [NSString stringWithFormat:@"取消%@中 %lu/%lu", name, (unsigned long)_state.confirmed, (unsigned long)_state.total] :
        [NSString stringWithFormat:@"讀取%@中 · %lu 項", name, (unsigned long)_state.total];
    if (self.verificationVisible) text = [NSString stringWithFormat:@"請完成抖音驗證 · 已讀取 %lu 項，進度保留",(unsigned long)_state.total];
    else if (self.pauseReason.length) text = [NSString stringWithFormat:@"%@\n長按原列表或到列表清理設定查看",self.pauseReason];
    if (self.collectionSelection && self.folder && !_state.removing && !self.pauseReason.length && !self.verificationVisible)
        text = [NSString stringWithFormat:@"讀取收藏夾 %lu/%lu · %@\n已讀取 %lu 項作品",(unsigned long)self.folderIndex+1,(unsigned long)self.folders.count,
            DY778Read(self.folder,@"favoriteFolderName") ?: @"未命名",(unsigned long)_state.total];
    if (self.collectionSelection && self.collectionScope==DY778ListCollectionUnclassified && !_state.removing && !self.pauseReason.length && !self.verificationVisible)
        text=self.classificationReady ? [NSString stringWithFormat:@"篩選未分類收藏中 · %lu 項",(unsigned long)self.snapshot.count] :
            [NSString stringWithFormat:@"核對分類歸屬 %lu/%lu · %@\n已核對 %lu 項，尚未執行清理",(unsigned long)self.folderIndex+1,(unsigned long)self.folders.count,DY778Read(self.folder,@"favoriteFolderName") ?: @"未命名",(unsigned long)self.classifiedIDs.count];
    self.progressMessage = text;
    [NSNotificationCenter.defaultCenter postNotificationName:DY778ListClearChangedNotification object:self];
    NSString *token = self.toastToken; uint64_t generation = _state.generation;
    __weak typeof(self) weakSelf = self;
    dispatch_block_t stopAction = ^{
        DY778ListClearJob *job = weakSelf;
        if (job && job->_state.active && job->_state.generation == generation && [job.toastToken isEqualToString:token])
            [job stop:@"已停止後續清理"];
    };
    if (beginning) DY778BeginProgressToast(@"listClear", token, text, stopAction);
    else DY778ShowProgressToast(@"listClear", token, text, stopAction);
}
- (void)finish:(NSString *)message success:(BOOL)success uncertain:(BOOL)uncertain {
    if (!_state.active) return;
    BOOL shouldRefresh = _state.confirmed || self.receipt.submitted || uncertain;
    NSString *token = self.toastToken;
    DY778ListClearStop(&_state); DY778ListRelease(self);
    [self.folderRequest cancel]; self.folderRequest=nil; self.folderReader=nil; self.folder=nil; self.folders=nil; self.readModelsCheckpoint=nil; self.classifiedIDs=nil;
    [self.monitor invalidate]; self.monitor = nil;
    DY778ListClearCancel(self.receipt.task);
    SEL cancel = NSSelectorFromString(@"cancelCurrentRequest");
    if (DY778ListClearMethod(self.dataController, cancel, 'B', 2)) {
        @try { ((BOOL (*)(id, SEL))objc_msgSend)(self.dataController, cancel); } @catch (__unused NSException *exception) {}
    }
    self.receipt.current = nil; self.receipt = nil; self.dataController = nil;
    self.pauseReason = nil; self.readCheckpoint = nil; self.verificationVisible = NO;
    self.snapshot = nil; self.seenIDs = nil; self.seenCursors = nil;
    NSString *text = success ? message : [NSString stringWithFormat:@"%@\n已確認取消 %lu 項%@", message,
        (unsigned long)_state.confirmed, uncertain ? @"，請重新整理核對" : @""];
    self.progressMessage = text;
    [NSNotificationCenter.defaultCenter postNotificationName:DY778ListClearChangedNotification object:self];
    DY778FinishProgressToast(@"listClear", token, text, success);
    self.toastToken = nil; self.user = nil;
    if (shouldRefresh) {
        uint64_t generation = _state.generation; NSString *account = self.account; DY778ListKind kind = self.kind;
        __weak typeof(self) weakSelf = self; __weak UIViewController *owner = self.owner, *mergedContainer = self.mergedContainer;
        dispatch_async(dispatch_get_main_queue(), ^{
            DY778ListClearJob *job = weakSelf;
            if (job && !job->_state.active && job->_state.generation == generation)
                DY778ListClearRefreshProfile(owner, mergedContainer, kind, account);
        });
    }
}
- (void)stop:(NSString *)reason {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(), ^{ [self stop:reason]; }); return; }
    [self finish:reason success:NO uncertain:_state.removing && _state.waiting && self.receipt.submitted && !self.receipt.received];
}
- (void)tick {
    if (![self current]) return;
    BOOL foreground = UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
    BOOL verifying = DY778ListClearVerificationVisible();
    if (verifying || !foreground) {
        if (verifying) self.slowed = YES;
        self.verificationVisible = verifying;
        self.timeoutAt = CACurrentMediaTime() + 30;
        [self updateProgress]; return;
    }
    if (self.verificationVisible) {
        self.verificationVisible = NO; self.nextStepAt = CACurrentMediaTime() + 3;
        self.timeoutAt = CACurrentMediaTime() + 30; [self updateProgress];
    }
    if (_state.waiting && !self.pauseReason.length && CACurrentMediaTime() >= self.timeoutAt) {
        self.pauseReason = _state.removing ? @"本批結果尚未返回，等待官方回執；不會重複提交" : @"本頁尚未返回，進度已保留；完成驗證後等待返回";
        [self updateProgress];
    }
    if (!DY778ListClearMayAdvance(_state.active,_state.waiting,self.pauseReason.length,foreground,verifying,CACurrentMediaTime(),self.nextStepAt)) return;
    if (_state.removing) [self removeNextBatch]; else [self readPage:self.nextFirst];
}
- (void)resumeReading {
    if (![self current] || !self.pauseReason.length || _state.removing || _state.waiting) return;
    if (DY778ListClearVerificationVisible()) { DY778Toast(@"請先完成抖音驗證，再繼續讀取"); return; }
    id reader=nil;
    if (self.folderReader) {
        [self.folderRequest cancel]; self.folderRequest=nil;
        if (![self prepareFolderReader]) return;
        reader=self.folderReader;
    } else {
        NSArray *classNames=@[@"AWEFamiliarRecommendWorkDataController",@"AWEFavoriteAwemeDataController",@"AWEUserLikesDataManager"];
        Class cls=NSClassFromString([classNames objectAtIndex:self.kind]);
        @try {
            if (self.kind==DY778ListRecommendations) {
                NSString *secID=DY778Identifier(DY778Read(self.user,@"secUserID"));
                reader=secID.length && [cls instancesRespondToSelector:NSSelectorFromString(@"initWithSecUserID:")] ? [[cls alloc] initWithSecUserID:secID] : nil;
            } else if (self.kind==DY778ListCollections) reader=cls ? [[cls alloc] init] : nil;
            else reader=cls && [cls instancesRespondToSelector:NSSelectorFromString(@"initWithUserID:")] ? [[cls alloc] initWithUserID:self.account] : nil;
        } @catch (__unused NSException *exception) { reader=nil; }
        BOOL configured=reader && (self.kind==DY778ListCollections ? DY778Write(reader,@"user",self.user) : DY778Write(reader,@"isCurrentUser",@YES));
        if (!configured) { [self stop:@"列表無法重新初始化，請重新讀取"]; return; }
    }
    for (NSString *key in self.readCheckpoint) {
        if (!DY778Write(reader,key,self.readCheckpoint[key])) { [self stop:@"分頁位置無法恢復，請重新讀取"]; return; }
    }
    if (!DY778Write(reader,@"dataSource",[self.readModelsCheckpoint mutableCopy] ?: [NSMutableArray new])) { [self stop:@"列表狀態無法恢復，請重新讀取"]; return; }
    if (!self.folderReader) self.dataController=reader;
    NSTimeInterval now=CACurrentMediaTime(); NSTimeInterval retryDelay=MAX(3.0,self.nextStepAt-now);
    self.pauseReason = nil; self.slowed = YES; self.nextStepAt = now+retryDelay; [self updateProgress];
}
- (void)showTaskFrom:(UIViewController *)source {
    if (!_state.active || !source || source.presentedViewController) return;
    NSString *status = self.pauseReason ?: (_state.removing ? @"正在按已讀取範圍取消記錄" : @"正在讀取本次選擇的範圍");
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"%@清理進度",DY778ListClearName(self.kind)]
        message:[NSString stringWithFormat:@"%@\n已讀取 %lu 項，已確認取消 %lu 項。\n可在抖音內切換頁面；退到背景會停止。",status,(unsigned long)_state.total,(unsigned long)_state.confirmed] preferredStyle:UIAlertControllerStyleAlert];
    uint64_t generation = _state.generation;
    __weak UIAlertController *weakTaskAlert=alert;
    if (self.pauseReason.length && !_state.waiting && !_state.removing && self.snapshot.count<self.readLimit) [alert addAction:[UIAlertAction actionWithTitle:@"重試目前讀取" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        if (self->_state.active && self->_state.generation == generation) [self resumeReading];
    }]];
    if (self.pauseReason.length && !_state.waiting && !_state.removing && self.snapshot.count && (!self.collectionSelection || self.collectionScope!=DY778ListCollectionUnclassified || self.classificationReady)) [alert addAction:[UIAlertAction actionWithTitle:@"僅清理已讀取範圍…" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action) {
        [weakTaskAlert dismissViewControllerAnimated:YES completion:^{
            DY778Confirm(source,@"清理已讀取的作品？",[NSString stringWithFormat:@"後續列表尚未讀取。本次僅取消已讀取的 %lu 項%@，其餘作品保留。",(unsigned long)self.snapshot.count,DY778ListClearName(self.kind)],@"確認清理已讀範圍",YES,^{
                if (self->_state.active && self->_state.generation==generation && !self->_state.waiting && !self->_state.removing) [self beginRemoval];
            });
        }];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"停止本次任務" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action) {
        if (self->_state.active && self->_state.generation == generation) [self stop:@"已停止後續清理"];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"返回" style:UIAlertActionStyleCancel handler:nil]];
    DY778StyleController(alert); alert.view.tintColor = DY778Accent(); [source presentViewController:alert animated:YES completion:nil];
}
- (NSString *)cursor {
    id value = DY778Read(self.folderReader ?: self.dataController, self.kind == DY778ListCollections ? @"cursor" : @"maxCursor");
    return DY778Identifier(value) ?: @"";
}
- (void)readPage:(BOOL)first {
    if (![self current]) return;
    self.nextFirst = first;
    id reader=self.folderReader ?: self.dataController;
    if ([DY778Read(reader,@"isRequestOnAir") boolValue]) {
        self.pauseReason=@"列表請求仍在進行，暫不重複提交；可稍後重試"; [self updateProgress]; return;
    }
    NSMutableDictionary *checkpoint = [NSMutableDictionary new];
    NSMutableArray *checkpointKeys=[NSMutableArray arrayWithArray:@[@"cursor",@"maxCursor",@"minCursor",@"maxRequestCursor",@"minRequestCursor",@"initialMinRequestCursor",@"refreshHasMore",@"loadmoreHasMore",@"refreshHasPrevious",@"loadPreviousHasPrevious",@"hasMore"]];
    if (!self.folderReader && self.kind==DY778ListCollections) [checkpointKeys addObjectsFromArray:@[@"defaultFavoriteParams",@"classWord",@"enterFrom",@"pageSize"]];
    for (NSString *key in checkpointKeys) {
        if ([key isEqual:@"hasMore"] && ![reader respondsToSelector:NSSelectorFromString(@"setHasMore:")]) continue;
        id value = DY778Read(reader,key);
        if ([value isKindOfClass:NSNumber.class] || [value isKindOfClass:NSString.class]) checkpoint[key] = value;
        else if ([key isEqual:@"defaultFavoriteParams"] && [value isKindOfClass:NSDictionary.class]) [checkpoint setObject:[value copy] forKey:key];
    }
    self.readCheckpoint = checkpoint;
    id existing = DY778Read(reader,@"dataSource");
    self.readModelsCheckpoint = [existing isKindOfClass:NSArray.class] ? [existing copy] : @[];
    uint64_t ticket = DY778ListClearIssue(&_state), generation = _state.generation;
    if (!ticket) return;
    SEL selector = NSSelectorFromString(first ? @"refreshWithCompletion:" : @"loadMoreWithCompletion:");
    if (!DY778ListClearObjectArguments(reader, selector, 3)) { [self stop:@"目前版本的列表讀取介面不可用，尚未執行取消"]; return; }
    self.requestStartedAt = CACurrentMediaTime(); self.timeoutAt = self.requestStartedAt + 30;
    __weak typeof(self) weakSelf = self;
    __block NSNumber *folderMore = nil;
    __block NSString *folderCursor = nil;
    __block id folderDisabled = nil;
    void (^completion)(NSArray *, NSError *) = ^(NSArray *items, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            DY778ListClearJob *job = weakSelf;
            if (!job || !DY778ListClearIsCurrent(&job->_state, generation, ticket) ||
                ![job current] || !DY778ListClearConsume(&job->_state, generation, ticket)) return;
            if (error || ![items isKindOfClass:NSArray.class]) {
                job.readRetryCount=MIN(job.readRetryCount+1,(NSUInteger)3);
                job.nextStepAt=CACurrentMediaTime()+DY778ListClearReadRetryDelay(job.readRetryCount);
                job.pauseReason = DY778ListClearVerificationVisible() ? @"檢測到抖音驗證，讀取已暫停；完成驗證後可繼續" : @"列表讀取請求未成功，尚未執行取消；請檢查網路後重試";
                job.slowed = YES; [job updateProgress]; return;
            }
            job.pauseReason = nil; job.readRetryCount=0;
            if (job.collectionSelection && job.collectionScope==DY778ListCollectionUnclassified && !job.classificationReady) {
                [job readClassificationItems:items disabled:folderDisabled more:folderMore cursor:folderCursor]; return;
            }
            NSUInteger before = job.snapshot.count; BOOL capped=NO;
            Class awemeClass = NSClassFromString(@"AWEAwemeModel");
            for (id model in items) {
                NSString *identifier = DY778ListClearID(DY778Read(model, @"itemID"));
                if (!identifier || !awemeClass || ![model isKindOfClass:awemeClass]) { job.hasUnavailableItems = YES; continue; }
                if ([job.classifiedIDs containsObject:identifier] || [job.seenIDs containsObject:identifier]) continue;
                if (job.snapshot.count >= job.readLimit) { capped=YES; break; }
                [job.seenIDs addObject:identifier]; [job.snapshot addObject:model];
            }
            id moreValue = job.folderReader ? folderMore : DY778ListMore(job.dataController);
            if (![moreValue isKindOfClass:NSNumber.class]) { job->_state.total=job.snapshot.count; job.pauseReason=@"分頁狀態暫不可用，已保留讀取結果"; [job updateProgress]; return; }
            BOOL more = [moreValue boolValue]; NSString *cursor = job.folderReader ? folderCursor : [job cursor];
            BOOL advanced = cursor.length && ![job.seenCursors containsObject:cursor];
            if (cursor.length) [job.seenCursors addObject:cursor];
            if (job.collectionSelection && (job.folderReader || job.collectionScope==DY778ListCollectionUnclassified) && items.count) job->_state.emptyPages=0;
            DY778ListClearDecision decision = DY778ListClearLimitedPage(&job->_state, job.snapshot.count - before, more, advanced, job.readLimit);
            [job updateProgress];
            if (decision == DY778ListClearLimit) { [job stop:@"已到本次讀取上限，尚未執行取消，請減少讀取數量"]; return; }
            if (decision == DY778ListClearNoProgress || decision == DY778ListClearInvalid) { job.pauseReason=@"本頁未返回新的分頁位置，已保留讀取結果"; job.slowed=YES; [job updateProgress]; return; }
            if (decision == DY778ListClearComplete) {
                if (job.collectionSelection && job.snapshot.count>=job.readLimit && (capped || more || (job.folderReader && job.folderIndex+1<job.folders.count))) {
                    job.pauseReason=@"已達單次讀取上限，尚未清理；可在進度中確認僅清理已讀範圍"; [job updateProgress]; return;
                }
                [job completeReadScope]; return;
            }
            job.nextFirst = NO; job.readCheckpoint = nil;
            job.nextStepAt = CACurrentMediaTime() + DY778ListClearDelay(NO,job->_state.pages,job.slowed);
        });
    };
    @try {
        if (self.folderReader) {
            self.folderRequest=[DY778ListNativeRequest account:self.account target:nil model:NSClassFromString(@"AWEFavoriteFileVideoResponseModel") invoke:^{
                ((void (*)(id,SEL,id))objc_msgSend)(reader,selector,^{ });
            } completion:^(id response,NSError *error) {
                folderMore=DY778ListMore(response);
                folderCursor=DY778Identifier(DY778Read(response,@"cursor"));
                folderDisabled=DY778Read(response,@"disabledItemIds");
                id items=DY778Read(response,@"awemeList");
                DY778ListClearJob *job=weakSelf;
                if (job && DY778ListClearIsCurrent(&job->_state,generation,ticket)) {
                    id disabled=DY778Read(response,@"disabledItemIds");
                    if ([disabled isKindOfClass:NSArray.class] && [disabled count]) job.hasUnavailableItems=YES;
                }
                completion(items,error);
            }];
        } else ((void (*)(id, SEL, id))objc_msgSend)(reader, selector, completion);
    }
    @catch (__unused NSException *exception) { [self stop:@"列表讀取未能完成，尚未執行任何取消"]; }
}
- (void)readClassificationItems:(NSArray *)items disabled:(id)disabled more:(NSNumber *)more cursor:(NSString *)cursor {
    if (![more isKindOfClass:NSNumber.class]) { self.pauseReason=@"分類分頁狀態暫不可用，未執行清理；請繼續讀取"; [self updateProgress]; return; }
    NSMutableSet *pageIDs=[NSMutableSet new]; BOOL invalid=NO;
    Class awemeClass=NSClassFromString(@"AWEAwemeModel");
    for (id model in items) {
        NSString *identifier=DY778ListClearID(DY778Read(model,@"itemID"));
        if (!identifier || !awemeClass || ![model isKindOfClass:awemeClass]) { invalid=YES; break; }
        [pageIDs addObject:identifier];
    }
    if (disabled && ![disabled isKindOfClass:NSArray.class]) invalid=YES;
    if ([disabled isKindOfClass:NSArray.class]) for (id value in disabled) {
        NSString *identifier=DY778ListClearID(value); if (!identifier) { invalid=YES; break; } [pageIDs addObject:identifier];
    }
    if (invalid) { self.pauseReason=@"部分作品的分類歸屬無法確認，未執行清理；請重試或選擇明確的資料夾"; [self updateProgress]; return; }
    [pageIDs minusSet:self.classifiedIDs];
    if (self.classifiedIDs.count+pageIDs.count>DY778_LIST_CLEAR_MAX_ITEMS) {
        self.pauseReason=@"分類核對已達單次上限，未執行清理；請改為分批選擇資料夾"; [self updateProgress]; return;
    }
    BOOL advanced=cursor.length && ![self.seenCursors containsObject:cursor];
    if (cursor.length) [self.seenCursors addObject:cursor];
    if (items.count || [disabled count]) _state.emptyPages=0;
    DY778ListClearDecision decision=DY778ListClearPage(&_state,pageIDs.count,more.boolValue,advanced);
    if (decision==DY778ListClearLimit || decision==DY778ListClearInvalid) { [self stop:@"分類核對未能完整完成，尚未執行清理"]; return; }
    [self.classifiedIDs unionSet:pageIDs];
    if (decision==DY778ListClearNoProgress) { self.pauseReason=@"分類分頁未正常推進，未執行清理；可繼續讀取"; self.slowed=YES; [self updateProgress]; return; }
    if (decision==DY778ListClearComplete) { [self completeReadScope]; return; }
    self.nextFirst=NO; self.readCheckpoint=nil;
    self.nextStepAt=CACurrentMediaTime()+DY778ListClearDelay(NO,_state.pages,self.slowed); [self updateProgress];
}
- (BOOL)prepareFolderReader {
    self.folderReader=nil;
    if (!self.folder) return YES;
    id allocated=[NSClassFromString(@"AWEFavoriteFileVideoDataController") alloc];
    if (!DY778ListMethod(allocated,@"initWithCollectsId:withCollectsName:","@","@@")) { [self stop:@"目前版本的收藏分類介面不可用"]; return NO; }
    @try { self.folderReader=[allocated initWithCollectsId:DY778Read(self.folder,@"favoriteFolderID") withCollectsName:DY778Read(self.folder,@"favoriteFolderName")]; }
    @catch (__unused NSException *exception) { }
    if (!self.folderReader) { [self stop:@"收藏分類準備失敗"]; return NO; }
    return YES;
}
- (void)completeReadScope {
    if (self.collectionSelection && self.folder && self.folderIndex+1<self.folders.count) {
        self.folderIndex++; self.folder=self.folders[self.folderIndex];
        if (![self prepareFolderReader]) return;
        [self.seenCursors removeAllObjects]; _state.emptyPages=0;
        self.nextFirst=YES; self.readCheckpoint=nil; self.readModelsCheckpoint=nil;
        self.nextStepAt=CACurrentMediaTime()+1.5; [self updateProgress]; return;
    }
    if (self.collectionSelection && self.collectionScope==DY778ListCollectionUnclassified && !self.classificationReady) {
        self.classificationReady=YES; self.folder=nil; self.folderReader=nil; self.folderRequest=nil;
        [self.seenCursors removeAllObjects]; _state.total=0; _state.emptyPages=0;
        self.nextFirst=YES; self.readCheckpoint=nil; self.readModelsCheckpoint=nil;
        self.nextStepAt=CACurrentMediaTime()+1.5; [self updateProgress]; return;
    }
    if (!self.snapshot.count) {
        [self finish:self.hasUnavailableItems ? @"部分作品無法讀取，請手動核對" : @"目前沒有可清理的作品" success:!self.hasUnavailableItems uncertain:NO]; return;
    }
    [self beginRemoval];
}
- (void)beginRemoval {
    if (![self current] || _state.waiting || _state.removing || !self.snapshot.count) return;
    if (self.collectionSelection && self.collectionScope==DY778ListCollectionUnclassified && !self.classificationReady) {
        self.pauseReason=@"分類歸屬尚未核對完成，不能開始清理"; [self updateProgress]; return;
    }
    if (self.reverseOrder) self.snapshot=[[[self.snapshot reverseObjectEnumerator] allObjects] mutableCopy];
    _state.total=self.snapshot.count; _state.removing=YES; self.readCheckpoint=nil; self.readModelsCheckpoint=nil; self.pauseReason=nil;
    self.nextStepAt=CACurrentMediaTime()+1; [self updateProgress];
}
- (void)removeNextBatch {
    if (![self current]) return;
    NSUInteger offset = _state.confirmed;
    if (offset >= self.snapshot.count) { [self stop:@"列表狀態已變化，請返回原列表核對"]; return; }
    NSUInteger count = MIN((NSUInteger)DY778_LIST_CLEAR_BATCH, self.snapshot.count - offset);
    NSArray *models = [self.snapshot subarrayWithRange:NSMakeRange(offset, count)];
    NSMutableSet *ids = [NSMutableSet set]; NSMutableArray *paths = [NSMutableArray array];
    for (NSUInteger index = 0; index < models.count; index++) {
        NSString *identifier = DY778ListClearID(DY778Read(models[index], @"itemID"));
        if (!identifier || [ids containsObject:identifier]) { [self stop:@"作品標識已變化，已停止後續處理"]; return; }
        [ids addObject:identifier]; [paths addObject:[NSIndexPath indexPathForItem:(NSInteger)index inSection:0]];
    }
    if (!DY778Write(self.dataController, @"dataSource", [models mutableCopy])) { [self stop:@"目前版本無法準備取消操作，已停止後續處理"]; return; }
    uint64_t ticket = DY778ListClearIssue(&_state), generation = _state.generation;
    if (!ticket) return;
    DY778ListClearReceipt *receipt = [DY778ListClearReceipt new]; receipt.kind = self.kind; receipt.expectedIDs = ids; self.receipt = receipt;
    __weak typeof(self) weakSelf = self;
    receipt.current = ^BOOL {
        DY778ListClearJob *job = weakSelf;
        return job && DY778ListClearIsCurrent(&job->_state, generation, ticket) && [job current];
    };
    self.requestStartedAt = CACurrentMediaTime(); self.timeoutAt = self.requestStartedAt + 30;
    [self updateProgress];
    void (^completion)(BOOL) = ^(__unused BOOL nativeSuccess) {
        dispatch_async(dispatch_get_main_queue(), ^{
            DY778ListClearJob *job = weakSelf;
            if (!job || !DY778ListClearIsCurrent(&job->_state, generation, ticket) ||
                ![job current] || !DY778ListClearConsume(&job->_state, generation, ticket)) return;
            job.pauseReason = nil;
            BOOL verified = receipt.intercepted && receipt.received && receipt.verified;
            DY778ListClearDecision result = DY778ListClearBatchResult(&job->_state, count, receipt.failedIDs.count, verified);
            receipt.current = nil;
            if (result == DY778ListClearInvalid) {
                [job finish:receipt.failureReason ?: @"本批結果未能確認，已停止" success:NO uncertain:receipt.submitted]; return;
            }
            if (result == DY778ListClearPartial) {
                [job finish:[NSString stringWithFormat:@"本批 %lu 項未能取消，已停止", (unsigned long)receipt.failedIDs.count] success:NO uncertain:NO]; return;
            }
            [job updateProgress];
            if (result == DY778ListClearComplete) {
                NSString *message = [NSString stringWithFormat:@"已取消%@ %lu 項%@", DY778ListClearName(job.kind), (unsigned long)job->_state.confirmed,
                    job.hasUnavailableItems ? @"\n部分條目需手動核對" : @""];
                [job finish:message success:YES uncertain:NO]; return;
            }
            job.receipt = nil;
            job.nextStepAt = CACurrentMediaTime() + DY778ListClearDelay(YES,job->_state.confirmed,job.slowed);
        });
    };
    NSMutableDictionary *threadState = NSThread.currentThread.threadDictionary;
    id previous = threadState[DY778ListClearScopeKey]; threadState[DY778ListClearScopeKey] = receipt;
    @try {
        ((void (*)(id, SEL, id, id))objc_msgSend)(self.dataController, NSSelectorFromString(@"removeItemsAtIndexPaths:completion:"), paths, completion);
    } @catch (__unused NSException *exception) { [self stop:@"取消操作未能正常完成，已停止後續處理"]; }
    @finally {
        if (previous) threadState[DY778ListClearScopeKey] = previous; else [threadState removeObjectForKey:DY778ListClearScopeKey];
    }
    if (_state.active && _state.generation == generation) {
        if (!receipt.intercepted) [self finish:@"未捕獲本批請求，已停止" success:NO uncertain:YES];
        else if (!receipt.submitted && receipt.failureReason.length) [self stop:receipt.failureReason];
    }
}
- (void)startKind:(DY778ListKind)kind user:(id)user owner:(UIViewController *)owner mergedContainer:(UIViewController *)mergedContainer {
    if (_state.active || !DY778ListAcquire(self)) { DY778Toast(@"已有清理任務正在進行，請先完成或停止"); return; }
    self.kind = kind; self.account = DY778CurrentAccountID(); self.user = user; self.owner = owner;
    self.mergedContainer = mergedContainer;
    self.classificationReady=!self.collectionSelection || self.collectionScope!=DY778ListCollectionUnclassified || !self.folders.count;
    self.classifiedIDs=self.collectionSelection && self.collectionScope==DY778ListCollectionUnclassified ? [NSMutableSet new] : nil;
    self.hasUnavailableItems = NO; self.toastToken = NSUUID.UUID.UUIDString; self.taskID=self.toastToken; self.progressMessage=nil;
    self.pauseReason = nil; self.readCheckpoint = nil; self.readRetryCount=0; self.slowed = NO; self.verificationVisible = NO;
    self.nextFirst = YES; self.nextStepAt = CACurrentMediaTime();
    if (!self.readLimit) self.readLimit = DY778_LIST_CLEAR_DEFAULT_ITEMS;
    DY778ListClearBegin(&_state); [self updateProgressBeginning:YES];
    if (![self current] || (!self.fromSettings && (!DY778ListClearOwnProfile(owner,self.account,NULL) || !DY778ListClearProfileVisible(owner))) || ![DY778Identifier(DY778Read(user, @"userID")) isEqualToString:self.account]) { [self stop:@"帳號資料已變化，請返回自己的主頁重試"]; return; }
    if ((kind == DY778ListRecommendations && !DY778ListClearPostReady) || (kind != DY778ListRecommendations && !DY778ListClearGetReady)) {
        [self stop:@"目前版本的結果校驗介面不可用，尚未執行取消"]; return;
    }
    NSString *className = @[@"AWEFamiliarRecommendWorkDataController", @"AWEFavoriteAwemeDataController", @"AWEUserLikesDataManager"][kind];
    Class cls = NSClassFromString(className);
    @try {
        if (kind == DY778ListRecommendations) {
            NSString *secID = DY778Identifier(DY778Read(user, @"secUserID"));
            if (!secID.length || ![cls instancesRespondToSelector:@selector(initWithSecUserID:)]) { [self stop:@"未能讀取目前帳號的完整資料，尚未執行取消"]; return; }
            self.dataController = [[cls alloc] initWithSecUserID:secID];
        } else if (kind == DY778ListLikes) {
            if (![cls instancesRespondToSelector:@selector(initWithUserID:)]) { [self stop:@"目前版本的喜歡列表介面不可用"]; return; }
            self.dataController = [[cls alloc] initWithUserID:self.account];
        } else { self.dataController = [[cls alloc] init]; }
    } @catch (__unused NSException *exception) { [self stop:@"列表準備失敗，尚未執行取消"]; return; }
    BOOL configured = kind == DY778ListCollections ? DY778Write(self.dataController, @"user", user) : DY778Write(self.dataController, @"isCurrentUser", @YES);
    if (!configured || !DY778ListClearObjectArguments(self.dataController, NSSelectorFromString(@"removeItemsAtIndexPaths:completion:"), 4)) {
        [self stop:@"目前版本的批次取消介面不可用，尚未執行取消"]; return;
    }
    if (![self prepareFolderReader]) return;
    self.snapshot = [NSMutableArray array]; self.seenIDs = [NSMutableSet set]; self.seenCursors = [NSMutableSet set];
    __weak typeof(self) weakSelf = self;
    self.monitor = [NSTimer timerWithTimeInterval:1 repeats:YES block:^(__unused NSTimer *timer) { [weakSelf tick]; }];
    [NSRunLoop.mainRunLoop addTimer:self.monitor forMode:NSRunLoopCommonModes];
    [self tick];
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    return DY778Bool(DY778ListClearEnabledKey) && DY778ListClearTargetForView(gesture.view, NULL, NULL, NULL, NULL);
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other { return YES; }
- (void)confirmKind:(DY778ListKind)kind user:(id)user owner:(UIViewController *)owner merged:(UIViewController *)merged limit:(NSUInteger)limit {
    if (!owner || owner.presentedViewController || _state.active) return;
    NSString *name = DY778ListClearName(kind), *account = DY778CurrentAccountID();
    BOOL settings=self.fromSettings; id folder=self.folder;
    NSString *scope = limit == DY778_LIST_CLEAR_MAX_ITEMS ? @"全部可讀取作品（最多30000項）" : [NSString stringWithFormat:@"列表前 %lu 項可讀取作品",(unsigned long)limit];
    NSString *message = [NSString stringWithFormat:@"將讀取%@，然後取消對應%@。不會刪除作品，無法一鍵撤銷。%@\n\n按抖音返回的列表順序讀取，通常為最近記錄在前；倒序只改變本次已讀取範圍內的清理順序，不代表全列表最舊記錄。\n\n可返回首頁正常瀏覽。遇到驗證時保留進度，請完成官方驗證；退到背景、切換帳號或關閉功能會停止。",scope,name,kind == DY778ListCollections ? @"僅處理作品收藏。" : @""];
    if (self.folder) message=[NSString stringWithFormat:@"收藏夾：%@\n將取消該夾內選定作品的收藏，作品也會從其他收藏位置移除；收藏夾本身保留。\n\n%@",DY778Read(self.folder,@"favoriteFolderName") ?: @"未命名",message];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"確認清理%@",name] message:message preferredStyle:UIAlertControllerStyleAlert];
    __weak UIViewController *weakOwner = owner, *weakMerged = merged;
    __weak UIAlertController *weakConfirmation=alert;
    for (NSNumber *reverse in @[@NO,@YES]) {
        [alert addAction:[UIAlertAction actionWithTitle:reverse.boolValue ? @"倒序清理已讀取範圍" : @"按列表順序清理" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action) {
            [weakConfirmation dismissViewControllerAnimated:YES completion:^{
                if (!DY778Bool(DY778ListClearEnabledKey) || ![account isEqual:DY778CurrentAccountID()] || (!settings && !DY778ListClearOwnProfile(weakOwner,account,NULL)) || self->_state.active) { DY778Toast(@"帳號或任務已變化，請重新操作"); return; }
                self.fromSettings=settings; self.folder=folder; self.collectionSelection=NO; self.folders=nil; self.selectedFolderIDs=nil; self.collectionScope=folder ? DY778ListCollectionFolders : DY778ListCollectionAll;
                self.readLimit = limit; self.reverseOrder = reverse.boolValue;
                [self startKind:kind user:user owner:weakOwner mergedContainer:weakMerged];
            }];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"暫不操作" style:UIAlertActionStyleCancel handler:nil]];
    DY778StyleController(alert); alert.view.tintColor = DY778Accent(); [owner presentViewController:alert animated:YES completion:nil];
}
- (void)longPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateBegan || !DY778Bool(DY778ListClearEnabledKey)) return;
    UIViewController *owner = nil, *mergedContainer = nil; id user = nil; DY778ListKind kind;
    if (!DY778ListClearTargetForView(gesture.view, &owner, &kind, &user, &mergedContainer)) return;
    [self chooseKind:kind user:user owner:owner merged:mergedContainer settings:NO folder:nil];
}
- (void)chooseKind:(DY778ListKind)kind user:(id)user owner:(UIViewController *)owner merged:(UIViewController *)mergedContainer settings:(BOOL)settings folder:(id)folder {
    if (_state.active) { [self showTaskFrom:owner]; return; }
    if (!owner || owner.presentedViewController || ![DY778ListID(DY778Read(user,@"userID")) isEqual:DY778CurrentAccountID()]) { DY778Toast(@"請先登入目前帳號並重新整理帳號資料"); return; }
    NSString *account=DY778CurrentAccountID();
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"本次讀取多少%@？",DY778ListClearName(kind)]
        message:@"建議分批處理，預設200項。輸入1–30000，或選擇全部；先讀取所選範圍，再進行清理。減少單次讀取量可減少連續請求，平台仍可能要求驗證。" preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) { field.text = @"200"; field.placeholder = @"本次讀取數量"; field.keyboardType = UIKeyboardTypeNumberPad; field.accessibilityLabel = @"本次讀取數量"; }];
    __weak UIAlertController *weakAlert = alert; __weak UIViewController *weakOwner = owner, *weakMerged = mergedContainer;
    void (^choose)(NSUInteger) = ^(NSUInteger count) {
        [weakAlert dismissViewControllerAnimated:YES completion:^{
            if (![account isEqual:DY778CurrentAccountID()] || self->_state.active) return;
            self.fromSettings=settings; self.folder=folder;
            if (settings) DY778Set(DY778ListClearEnabledKey,@YES);
            [self confirmKind:kind user:user owner:weakOwner merged:weakMerged limit:count];
        }];
    };
    [alert addAction:[UIAlertAction actionWithTitle:@"讀取指定數量" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSString *text = [weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        size_t count = 0;
        if (!DY778ListClearParseLimit(text.UTF8String,&count)) { DY778Toast(@"請輸入1–30000之間的整數"); return; }
        choose(count);
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"全部" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) { choose(DY778_LIST_CLEAR_MAX_ITEMS); }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    DY778StyleController(alert); alert.view.tintColor = DY778Accent(); [owner presentViewController:alert animated:YES completion:nil];
}
- (NSDictionary *)collectionState {
    DY778ListClearJob *job=self;
    if (job.kind!=DY778ListCollections || !job.taskID.length || ![job.account isEqual:DY778CurrentAccountID()]) return nil;
    return @{@"active":@(job.active), @"taskID":job.taskID, @"account":job.account,
        @"message":job.progressMessage ?: @"", @"total":@(job.collectionSelection && job.collectionScope==DY778ListCollectionUnclassified && !job.classificationReady ? 0 : job->_state.total), @"confirmed":@(job->_state.confirmed),
        @"removing":@(job->_state.removing), @"waiting":@(job->_state.waiting), @"paused":@(job.pauseReason.length>0),
        @"folders":job.folders ?: @[], @"folderIDs":job.selectedFolderIDs ?: @[], @"allWorks":@(job.collectionScope==DY778ListCollectionAll), @"unclassified":@(job.collectionScope==DY778ListCollectionUnclassified)};
}
@end

NSDictionary *DY778ListCollectionTaskState(void) { return [DY778ListClearJob.shared collectionState]; }
BOOL DY778ListStartCollectionClear(NSArray *folders, DY778ListCollectionScope scope, UIViewController *source) {
    DY778ListClearJob *job=DY778ListClearJob.shared; NSString *account=DY778CurrentAccountID(); id user=DY778ListCurrentUser();
    if (!source || !account.length || !user) { DY778Toast(@"帳號資料已變化，請重新進入"); return NO; }
    if (![folders isKindOfClass:NSArray.class] || folders.count>2000 || scope>DY778ListCollectionFolders || (scope==DY778ListCollectionFolders && !folders.count)) return NO;
    NSMutableArray *scopes=[NSMutableArray new], *ids=[NSMutableArray new];
    if (scope!=DY778ListCollectionAll) for (id folder in folders) {
        id countValue=DY778Read(folder,@"totalItemsNumber"); BOOL countKnown=[countValue isKindOfClass:NSNumber.class];
        int64_t itemCount=countKnown ? [countValue longLongValue] : 0;
        if (!countKnown && [countValue isKindOfClass:NSString.class] && [[countValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] isEqual:@"0"]) { countKnown=YES; itemCount=0; }
        if (scope==DY778ListCollectionUnclassified && DY778ListClearSkipEmptyFolder(countKnown,itemCount)) continue;
        NSString *fid=DY778ListID(DY778Read(folder,@"favoriteFolderID")), *author=DY778ListID(DY778Read(folder,@"authorID"));
        if (!fid || (author && ![author isEqual:account])) { DY778Toast(@"收藏夾資訊已變化，請重新讀取"); return NO; }
        if ([ids containsObject:fid]) continue;
        id name=DY778Read(folder,@"favoriteFolderName");
        [ids addObject:fid]; NSMutableDictionary *info=[@{@"favoriteFolderID":[NSDecimalNumber decimalNumberWithString:fid],
            @"favoriteFolderName":[name isKindOfClass:NSString.class] ? name : @"未命名收藏夾"} mutableCopy];
        id privacy=DY778Read(folder,@"isSecret"), count=DY778Read(folder,@"totalItemsNumber");
        if ([privacy isKindOfClass:NSNumber.class]) info[@"isSecret"]=privacy;
        if ([count isKindOfClass:NSNumber.class] || [count isKindOfClass:NSString.class]) info[@"totalItemsNumber"]=count;
        [scopes addObject:info];
    }
    if (job.active || !DY778ListAcquire(job)) { DY778Toast(@"已有清理任務正在進行，請先完成或停止"); return NO; }
    DY778Set(DY778ListClearEnabledKey,@YES);
    job.fromSettings=YES; job.collectionSelection=YES; job.collectionScope=scope; job.folders=scopes; job.selectedFolderIDs=scope==DY778ListCollectionFolders ? ids : @[];
    job.folderIndex=0; job.folder=scopes.firstObject; job.readLimit=DY778_LIST_CLEAR_MAX_ITEMS; job.reverseOrder=NO;
    [job startKind:DY778ListCollections user:user owner:source mergedContainer:nil]; return job.active;
}
void DY778ListShowClearTask(UIViewController *source) { [DY778ListClearJob.shared showTaskFrom:source]; }
void DY778ListStopCollectionClear(void) {
    DY778ListClearJob *job=DY778ListClearJob.shared;
    if (job.active && job.kind==DY778ListCollections) [job stop:@"已停止後續收藏清理"];
}

@interface DY778ListClearSettingsViewController : UITableViewController
@end
@implementation DY778ListClearSettingsViewController
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
- (void)viewDidLoad {
    [super viewDidLoad]; self.title = @"列表清理"; self.tableView.rowHeight = UITableViewAutomaticDimension; self.tableView.estimatedRowHeight = 72;
    self.tableView.sectionHeaderHeight = UITableViewAutomaticDimension; self.tableView.sectionFooterHeight = UITableViewAutomaticDimension;
    self.tableView.separatorInset = UIEdgeInsetsMake(0, 20, 0, 20);
    if (@available(iOS 15.0, *)) self.tableView.sectionHeaderTopPadding = 6;
    if (self.navigationController.viewControllers.firstObject == self)
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"返回" style:UIBarButtonItemStylePlain target:self action:@selector(close)];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:DY778PreferencesChangedNotification object:nil]; [self refresh];
}
- (void)dealloc { [NSNotificationCenter.defaultCenter removeObserver:self]; }
- (void)close { [self.navigationController dismissViewControllerAnimated:YES completion:nil]; }
- (void)refresh { DY778StyleController(self); self.tableView.backgroundColor = DY778Background(); [self.tableView reloadData]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section == 0 ? 2 : section == 1 ? 3 : 1; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return section == 0 ? @"清理設定" : section == 1 ? @"作品清理" : @"關注管理"; }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) return @"長按本人主頁的「推薦」「收藏」「喜歡」，或「喜歡」裡的「點讚」「推薦」小標題。可輸入本次讀取數量或選擇全部，預設200項；先讀完所選範圍再清理。普通點擊保持原用法。";
    if (section==2) return @"進入全螢幕關注列表後搜尋、篩選和選擇。「特別關注」包含抖音及DY778名單，預設保護；也可排除互關、密友及有備註使用者。手動排除按帳號保留，確認後才取消關注。";
    return @"會實際取消目前帳號的推薦、作品收藏或喜歡，無法一鍵撤銷；不刪除作品。失效、不可見作品及音樂、商品等非作品收藏需手動處理。\n\n按官方列表順序讀取，可選擇倒序清理已讀取範圍；倒序不等於選中全列表最舊作品。全部最多讀取30000項，建議分批。\n\n可返回首頁正常瀏覽，保持抖音前景。遇到官方驗證先完成驗證；請求仍在等待時保留進度，讀取報錯後可從目前任務繼續。未知清理結果不會重複提交。切帳號、退背景或關閉功能會停止。無法保證平台不彈驗證。";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.backgroundColor = DY778CardBackground(); cell.textLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:12]; cell.detailTextLabel.textColor = UIColor.secondaryLabelColor; cell.detailTextLabel.numberOfLines = 0;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    if (path.section == 0 && path.row == 1) {
        cell.textLabel.text = @"目前清理任務"; cell.detailTextLabel.text = DY778ListClearJob.shared.active ? @"查看進度、繼續暫停的讀取或停止任務" : DY778FollowClearActive() ? @"關注清理進行中，點擊查看" : @"目前沒有進行中的任務";
        cell.imageView.image = DY778MenuIcon(@"list.bullet.rectangle"); cell.imageView.tintColor = DY778Accent();
        cell.selectionStyle = UITableViewCellSelectionStyleDefault; cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else if (path.section == 0) {
        cell.textLabel.text = @"啟用列表清理"; cell.detailTextLabel.text = @"支援設定頁和主頁長按入口，關閉會停止目前清理";
        cell.imageView.image = DY778MenuIcon(@"hand.tap"); cell.imageView.tintColor = DY778Accent();
        UISwitch *toggle = [UISwitch new]; toggle.on = DY778Bool(DY778ListClearEnabledKey); toggle.onTintColor = DY778Accent();
        toggle.accessibilityLabel = cell.textLabel.text; [toggle addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged]; cell.accessoryView = toggle;
    } else {
        cell.textLabel.text = path.section==2 ? @"清理關注使用者" : @[@"清理推薦", @"清理收藏作品", @"清理喜歡"][path.row];
        cell.detailTextLabel.text = path.section==2 ? @"全螢幕列表 · 搜尋篩選 · 排除互關 · 選擇後清理" : @[@"直接選擇讀取數量，再清理作品推薦", @"多選收藏夾、全選資料夾或全部作品收藏", @"直接選擇讀取數量，再取消作品點讚"][path.row];
        cell.imageView.image = DY778MenuIcon(path.section==2 ? @"person.2" : @[@"arrowshape.turn.up.right", @"bookmark", @"heart"][path.row]); cell.imageView.tintColor = DY778Accent();
        cell.selectionStyle=UITableViewCellSelectionStyleDefault; cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section==2) { DY778PresentController(self,DY778FollowClearController()); return; }
    if (indexPath.section==1) {
        if (DY778ListClearJob.shared.active && (indexPath.row!=DY778ListCollections || DY778ListClearJob.shared.kind!=DY778ListCollections)) { [DY778ListClearJob.shared showTaskFrom:self]; return; }
        id user=DY778ListCurrentUser();
        if (!user) { DY778Toast(@"目前帳號資料未就緒，請先回到主頁重新整理"); return; }
        if (indexPath.row==DY778ListCollections) {
            DY778PresentController(self,DY778ListFoldersController());
        } else [DY778ListClearJob.shared chooseKind:(DY778ListKind)indexPath.row user:user owner:self merged:nil settings:YES folder:nil];
        return;
    }
    if (indexPath.section == 0 && indexPath.row == 1) {
        if (DY778ListClearJob.shared.active) [DY778ListClearJob.shared showTaskFrom:self];
        else if (DY778FollowClearActive()) DY778PresentController(self,DY778FollowClearController());
        else DY778Toast(@"目前沒有進行中的清理任務");
    }
}
- (void)toggle:(UISwitch *)toggle { DY778Set(DY778ListClearEnabledKey, @(toggle.on)); if (!toggle.on) DY778FollowClearStop(); }
@end

static void (*DY778ListClearOriginalRefresh)(id, SEL, id);
static void (*DY778ListClearOriginalTitle)(id, SEL, id, UIControlState);
static void (*DY778ListClearOriginalReload)(id, SEL);
static void DY778ListClearAttach(id cell) {
    if (![cell isKindOfClass:UIView.class]) return;
    if (objc_getAssociatedObject(cell, &DY778ListClearGestureKey)) return;
    UILongPressGestureRecognizer *gesture = [[UILongPressGestureRecognizer alloc] initWithTarget:DY778ListClearJob.shared action:@selector(longPress:)];
    gesture.minimumPressDuration = .65; gesture.allowableMovement = 12; gesture.cancelsTouchesInView = NO; gesture.delegate = DY778ListClearJob.shared;
    gesture.delaysTouchesBegan = NO; gesture.delaysTouchesEnded = NO;
    [(UIView *)cell addGestureRecognizer:gesture]; objc_setAssociatedObject(cell, &DY778ListClearGestureKey, gesture, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void DY778ListClearRefresh(id cell, SEL command, id config) {
    DY778ListClearOriginalRefresh(cell, command, config);
    DY778ListClearAttach(cell);
}
static void DY778ListClearTitle(id item, SEL command, id title, UIControlState state) {
    DY778ListClearOriginalTitle(item, command, title, state);
    DY778ListClearAttach(item);
}
static void DY778ListClearReload(id segment, SEL command) {
    DY778ListClearOriginalReload(segment, command);
    NSArray *items = DY778Read(segment, @"itemViews");
    if (![items isKindOfClass:NSArray.class] || items.count > 64) return;
    for (id item in items) if (DY778ListClearHostClass(item, @"AWERLSegmentItemView")) DY778ListClearAttach(item);
}
static BOOL DY778ListClearInstallNetwork(Class cls, SEL selector, IMP replacement, IMP *original) {
    Method method = class_getClassMethod(cls, selector); if (!method) return NO;
    NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)];
    if (signature.numberOfArguments != 6 || signature.methodReturnType[0] != '@' ||
        [signature getArgumentTypeAtIndex:2][0] != '@' || [signature getArgumentTypeAtIndex:3][0] != '@' ||
        [signature getArgumentTypeAtIndex:4][0] != '#' || [signature getArgumentTypeAtIndex:5][0] != '@') return NO;
    return DY778Hook(object_getClass(cls), selector, replacement, original);
}
void DY778InstallListClear(void) {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(), ^{ DY778InstallListClear(); }); return; }
    (void)DY778ListClearJob.shared; DY778InstallListNative();
    Class service = NSClassFromString(@"AWENetworkService");
    if (!DY778ListClearGetReady)
        DY778ListClearGetReady = DY778ListClearInstallNetwork(service, NSSelectorFromString(@"getWithURLString:params:modelClass:completion:"), (IMP)DY778ListClearGet, (IMP *)&DY778ListClearOriginalGet);
    if (!DY778ListClearPostReady)
        DY778ListClearPostReady = DY778ListClearInstallNetwork(service, NSSelectorFromString(@"postWithURLString:params:modelClass:completion:"), (IMP)DY778ListClearPost, (IMP *)&DY778ListClearOriginalPost);
    if (!DY778ListClearCellReady) {
        Class cellClass = NSClassFromString(@"AWEProfileBaseHeaderSegmentCell"); SEL refresh = NSSelectorFromString(@"refreshWithConfig:");
        Method method = class_getInstanceMethod(cellClass, refresh);
        if (method) {
            NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)];
            if (signature.numberOfArguments == 3 && signature.methodReturnType[0] == 'v' && [signature getArgumentTypeAtIndex:2][0] == '@')
                DY778ListClearCellReady = DY778Hook(cellClass, refresh, (IMP)DY778ListClearRefresh, (IMP *)&DY778ListClearOriginalRefresh);
        }
    }
    if (!DY778ListClearLegacyReady) {
        Class legacyClass = NSClassFromString(@"AWERLSegmentItemView"); SEL titleSelector = @selector(setTitle:forState:);
        Method titleMethod = class_getInstanceMethod(legacyClass, titleSelector);
        if (titleMethod) {
            NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(titleMethod)];
            if (signature.numberOfArguments == 4 && signature.methodReturnType[0] == 'v' &&
                [signature getArgumentTypeAtIndex:2][0] == '@' && [signature getArgumentTypeAtIndex:3][0] == 'Q')
                DY778ListClearLegacyReady = DY778Hook(legacyClass, titleSelector, (IMP)DY778ListClearTitle, (IMP *)&DY778ListClearOriginalTitle);
        }
    }
    if (!DY778ListClearReloadReady) {
        Class segmentClass = NSClassFromString(@"AWERLSegmentView"); SEL reload = NSSelectorFromString(@"__reloadData");
        Method method = class_getInstanceMethod(segmentClass, reload);
        if (method) {
            NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)];
            if (signature.numberOfArguments == 2 && signature.methodReturnType[0] == 'v')
                DY778ListClearReloadReady = DY778Hook(segmentClass, reload, (IMP)DY778ListClearReload, (IMP *)&DY778ListClearOriginalReload);
        }
    }
    DY778RecordHook(@"列表清理 · 主頁長按", DY778ListClearCellReady);
    DY778RecordHook(@"列表清理 · 另一主頁佈局", DY778ListClearLegacyReady);
    DY778RecordHook(@"列表清理 · 主標籤重新整理", DY778ListClearReloadReady);
    DY778RecordHook(@"列表清理 · 喜歡與收藏回執", DY778ListClearGetReady);
    DY778RecordHook(@"列表清理 · 推薦回執", DY778ListClearPostReady);
}
UIViewController *DY778ListClearSettingsController(void) { return [DY778ListClearSettingsViewController new]; }
void DY778ResetListClear(void) {
    DY778Set(DY778ListClearEnabledKey, @NO); DY778FollowClearStop();
    [DY778ListClearJob.shared stop:@"已恢復預設設定，後續操作已停止"];
}
