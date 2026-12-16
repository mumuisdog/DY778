// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778FansLibraryUI.h"
#import "DY778FansLibrary.h"
#import "DY778FansService.h"
#import "DY778FansRowCell.h"
#import "DY778FansPresentationModel.h"
#import "DY778RadarUI.h"
#import "DY778RadarApi.h"
#import "DY778AccountScope.h"

@interface DY778FansBatchEditor : UIViewController
@property(nonatomic,strong) UITextView *input;
@property(nonatomic,strong) UISegmentedControl *inputMode;
@property(nonatomic,copy) void (^submit)(NSArray *);
@end
@implementation DY778FansBatchEditor
- (void)viewDidLoad {
    [super viewDidLoad]; self.title=@"批次新增主播"; DY778StyleController(self);
    self.view.backgroundColor=DY778Background();
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"新增" style:UIBarButtonItemStyleDone target:self action:@selector(add)];
    self.inputMode=[[UISegmentedControl alloc] initWithItems:@[@"抖音號 / 連結",@"使用者 UID"]];
    self.inputMode.selectedSegmentIndex=0; self.inputMode.translatesAutoresizingMaskIntoConstraints=NO;
    self.inputMode.accessibilityLabel=@"批次新增的輸入類型";
    UILabel *hint=DY778RadarLabel(@"一行一個，支援抖音號、使用者 UID 或主頁連結。純數字請先選對應類型；混合輸入可寫 UID:123。\n查詢並核對到資料後新增，返回主播庫預覽並儲存。",14,UIFontWeightRegular);
    hint.textColor=UIColor.secondaryLabelColor; hint.translatesAutoresizingMaskIntoConstraints=NO;
    self.input=[UITextView new]; self.input.translatesAutoresizingMaskIntoConstraints=NO;
    self.input.backgroundColor=DY778CardBackground(); self.input.textColor=UIColor.labelColor;
    self.input.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody]; self.input.adjustsFontForContentSizeCategory=YES;
    self.input.autocorrectionType=UITextAutocorrectionTypeNo; self.input.autocapitalizationType=UITextAutocapitalizationTypeNone;
    self.input.textContainerInset=UIEdgeInsetsMake(16,12,16,12); self.input.layer.cornerRadius=16;
    self.input.accessibilityLabel=@"主播抖音號、使用者 UID 或主頁連結，一行一個";
    [self.view addSubview:self.inputMode]; [self.view addSubview:hint]; [self.view addSubview:self.input];
    [NSLayoutConstraint activateConstraints:@[
        [hint.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:20],
        [hint.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-20],
        [self.inputMode.leadingAnchor constraintEqualToAnchor:hint.leadingAnchor],
        [self.inputMode.trailingAnchor constraintEqualToAnchor:hint.trailingAnchor],
        [self.inputMode.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:18],
        [self.inputMode.heightAnchor constraintGreaterThanOrEqualToConstant:32],
        [hint.topAnchor constraintEqualToAnchor:self.inputMode.bottomAnchor constant:14],
        [self.input.topAnchor constraintEqualToAnchor:hint.bottomAnchor constant:16],
        [self.input.leadingAnchor constraintEqualToAnchor:hint.leadingAnchor],
        [self.input.trailingAnchor constraintEqualToAnchor:hint.trailingAnchor],
        [self.input.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-20]]];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboard:) name:UIKeyboardWillChangeFrameNotification object:nil];
}
- (void)dealloc { [NSNotificationCenter.defaultCenter removeObserver:self]; }
- (void)keyboard:(NSNotification *)notification {
    CGRect frame=[self.view convertRect:[notification.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
    CGFloat overlap=MAX(0,CGRectGetMaxY(self.input.frame)-CGRectGetMinY(frame));
    self.input.contentInset=UIEdgeInsetsMake(0,0,overlap,0); self.input.scrollIndicatorInsets=self.input.contentInset;
}
- (void)add {
    NSError *error=nil; NSArray *items=DY778FansBatchInputsWithMode(self.input.text,self.inputMode.selectedSegmentIndex,&error);
    if (!items) { DY778Toast(error.localizedDescription); return; }
    [self.view endEditing:YES]; if (self.submit) self.submit(items);
    [self.navigationController popViewControllerAnimated:YES];
}
@end

@interface DY778FansLibraryEditor : UITableViewController <UISearchResultsUpdating>
@property(nonatomic,copy) NSString *account,*networkOwner,*busyKind,*progressToken,*status;
@property(nonatomic) NSUInteger accountGeneration,generation,index,added,duplicates,failed;
@property(nonatomic) BOOL invalidated,appeared,dirty;
@property(nonatomic,strong) NSMutableArray<NSDictionary *> *draft;
@property(nonatomic,copy) NSArray<NSDictionary *> *visible,*queue;
@property(nonatomic,strong) NSMutableSet *seenInputs;
@property(nonatomic,strong) NSMutableArray<NSString *> *failures;
@property(nonatomic,strong) NSMutableArray<NSDictionary *> *failedItems;
@property(nonatomic,strong) DY778FansService *service;
@property(nonatomic,strong) UISearchController *search;
@end
@implementation DY778FansLibraryEditor
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
- (void)viewDidLoad {
    [super viewDidLoad]; self.title=@"主播庫"; DY778StyleController(self);
    self.account=DY778CurrentAccountID() ?: @""; self.accountGeneration=DY778AccountScopeGeneration();
    self.networkOwner=[@"fans-library-" stringByAppendingString:NSUUID.UUID.UUIDString];
    self.service=[DY778FansService new]; self.draft=[DY778FansLibraryEntries(self.account) mutableCopy];
    self.tableView.rowHeight=UITableViewAutomaticDimension; self.tableView.estimatedRowHeight=90;
    self.tableView.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    self.tableView.backgroundColor=DY778Background(); self.tableView.separatorInset=UIEdgeInsetsMake(0,76,0,16);
    [self.tableView registerClass:DY778FansRowCell.class forCellReuseIdentifier:@"anchor"];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"儲存" style:UIBarButtonItemStyleDone target:self action:@selector(save)];
    self.search=[[UISearchController alloc] initWithSearchResultsController:nil]; self.search.searchResultsUpdater=self;
    self.search.obscuresBackgroundDuringPresentation=NO; self.search.searchBar.placeholder=@"搜尋庫內暱稱、抖音號或 UID";

    self.search.hidesNavigationBarDuringPresentation=NO;
    self.search.searchBar.searchBarStyle=UISearchBarStyleMinimal;
    self.search.searchBar.frame=CGRectMake(0,0,CGRectGetWidth(self.tableView.bounds),56);
    self.search.searchBar.autoresizingMask=UIViewAutoresizingFlexibleWidth;
    self.tableView.tableHeaderView=self.search.searchBar; self.definesPresentationContext=YES;
    self.status=@"修改後點擊儲存；返回放棄本次修改";
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(accountChanged) name:DY778AccountScopeChangedNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(pause) name:UIApplicationWillResignActiveNotification object:nil];
    [self rebuild];
}
- (void)dealloc {
    [self.service cancel]; [[DY778RadarNetwork shared] cancelOwner:self.networkOwner];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
- (BOOL)current {
    return !self.invalidated && [self.account isEqual:DY778CurrentAccountID() ?: @""] && self.accountGeneration==DY778AccountScopeGeneration();
}
- (void)accountChanged {
    if ([self current]) return;
    self.invalidated=YES; [self stop]; self.draft=[NSMutableArray new];
    self.status=@"帳號已變化，請返回後重新開啟主播庫"; self.navigationItem.rightBarButtonItem.enabled=NO; [self rebuild];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated]; if (self.appeared) return; self.appeared=YES;
    if ([self current] && self.account.length) [self refreshProfiles];
}
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.isMovingFromParentViewController || self.navigationController.isBeingDismissed) [self stop];
}
- (void)stop {
    self.generation++; [self.service cancel]; [[DY778RadarNetwork shared] cancelOwner:self.networkOwner];
    if (self.progressToken) DY778DismissProgressToast(@"fans-library",self.progressToken);
    self.progressToken=nil; self.busyKind=nil; self.queue=nil;
}
- (void)pause {
    if (!self.busyKind) return;
    BOOL batch=[self.busyKind isEqual:@"batch"]; [self stop];
    self.status=batch ? [NSString stringWithFormat:@"已暫停，已新增 %lu 位；可繼續編輯並儲存",(unsigned long)self.added] : @"資料更新已暫停，已有資料繼續保留";
    [self rebuild]; [self updateStatus];
}
- (void)rebuild {
    self.visible=DY778FansFilterLibrary(self.draft,self.search.searchBar.text);
    [UIView performWithoutAnimation:^{ [self.tableView reloadData]; }];
}
- (void)updateSearchResultsForSearchController:(UISearchController *)searchController { [self rebuild]; }
- (void)updateStatus {

    UITableViewCell *cell=[self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:1 inSection:0]];
    if (cell) {
        UIListContentConfiguration *content=[UIListContentConfiguration subtitleCellConfiguration];
        content.text=self.busyKind ? @"停止目前任務" : @"更新主播資料";
        content.secondaryText=self.busyKind ? self.status : @"複用快取，按順序補充頭像與暱稱";
        content.textProperties.color=DY778Accent(); content.secondaryTextProperties.numberOfLines=0; cell.contentConfiguration=content;
    }
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section==0 ? 2 : MAX((NSUInteger)1,self.visible.count); }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return section==0 ? @"編輯與預覽" : [NSString stringWithFormat:@"主播列表 · %lu 位",(unsigned long)self.draft.count];
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section==0) return @"批次新增支援抖音號、使用者 UID 或主頁連結，一行一個。點按主播可暫停查詢或移除，向左滑也可移除。儲存後生效，返回放棄修改。";
    return @"首次補齊資料後複用快取；滾動與搜尋不會重新查詢主播資料。";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section==0) return path.row==0 ? DY778RadarCell(@"批次新增主播",@"抖音號、使用者 UID 或連結 · 一行一個",@"person.badge.plus",YES) : DY778RadarCell(self.busyKind ? @"停止目前任務" : @"更新主播資料",self.busyKind ? self.status : @"複用快取，補充頭像、抖音暱稱與抖音號",@"arrow.clockwise",NO);
    if (!self.visible.count) return DY778RadarCell(self.draft.count ? @"沒有匹配的主播" : @"主播庫為空",self.draft.count ? @"可按暱稱、抖音號或 UID 搜尋" : @"點擊上方批次新增，儲存後開始使用",@"person.3",NO);
    DY778FansRowCell *cell=[tableView dequeueReusableCellWithIdentifier:@"anchor" forIndexPath:path];
    NSDictionary *entry=self.visible[(NSUInteger)path.row];
    [cell configureEntry:entry detail:[entry[@"enabled"] boolValue] ? @"參與星牌查詢" : @"已暫停查詢"];
    return cell;
}
- (void)replaceEntry:(NSDictionary *)entry {
    NSUInteger index=[self.draft indexOfObjectPassingTest:^BOOL(NSDictionary *old,NSUInteger i,BOOL *stop) { return [old[@"id"] isEqual:entry[@"id"]]; }];
    if (index==NSNotFound) return; self.draft[index]=entry;
    NSArray *filtered=DY778FansFilterLibrary(self.draft,self.search.searchBar.text);
    if (![[filtered valueForKey:@"id"] isEqual:[self.visible valueForKey:@"id"]]) { [self rebuild]; return; }
    self.visible=filtered;
    NSUInteger visibleIndex=[self.visible indexOfObjectPassingTest:^BOOL(NSDictionary *row,NSUInteger i,BOOL *stop) { return [row[@"id"] isEqual:entry[@"id"]]; }];
    if (visibleIndex==NSNotFound) return;
    DY778FansRowCell *cell=[self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:visibleIndex inSection:1]];
    if ([cell isKindOfClass:DY778FansRowCell.class]) [cell configureEntry:entry detail:[entry[@"enabled"] boolValue] ? @"參與星牌查詢" : @"已暫停查詢"];
}
- (void)removeEntry:(NSDictionary *)entry {
    if (![self current]) return;
    NSIndexSet *indices=[self.draft indexesOfObjectsPassingTest:^BOOL(NSDictionary *old,NSUInteger i,BOOL *stop) { return [old[@"id"] isEqual:entry[@"id"]]; }];
    [self.draft removeObjectsAtIndexes:indices]; self.dirty=YES; [self rebuild];
}
- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)path { return path.section==1 && self.visible.count && [self current]; }
- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)path {
    if (style==UITableViewCellEditingStyleDelete && (NSUInteger)path.row<self.visible.count) [self removeEntry:self.visible[(NSUInteger)path.row]];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES]; if (![self current]) { DY778Toast(@"帳號已變化，請重新開啟主播庫"); return; }
    if (path.section==0 && path.row==0) {
        if (!self.account.length) { DY778Toast(@"請先登入抖音，再新增主播"); return; }
        if (self.busyKind) [self pause];
        DY778FansBatchEditor *editor=[DY778FansBatchEditor new]; __weak typeof(self) weakSelf=self;
        editor.submit=^(NSArray *items) { [weakSelf beginBatch:items]; };
        self.search.active=NO; DY778PresentController(self,editor); return;
    }
    if (path.section==0) {
        if (self.busyKind) { [self pause]; return; }
        [self refreshProfiles]; return;
    }
    if ((NSUInteger)path.row>=self.visible.count) return;
    NSDictionary *entry=self.visible[(NSUInteger)path.row];
    UIAlertController *sheet=[UIAlertController alertControllerWithTitle:entry[@"name"] message:[NSString stringWithFormat:@"抖音號：%@",[entry[@"handle"] length] ? entry[@"handle"] : @"暫未提供"] preferredStyle:UIAlertControllerStyleActionSheet];
    sheet.overrideUserInterfaceStyle=DY778InterfaceStyle(); sheet.view.tintColor=DY778Accent(); __weak typeof(self) weakSelf=self;
    [sheet addAction:[UIAlertAction actionWithTitle:[entry[@"enabled"] boolValue] ? @"暫停查詢這位主播" : @"恢復查詢這位主播" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        if (![weakSelf current]) return; NSMutableDictionary *changed=[entry mutableCopy]; changed[@"enabled"]=@(![entry[@"enabled"] boolValue]); weakSelf.dirty=YES; [weakSelf replaceEntry:changed];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"從主播庫移除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) { [weakSelf removeEntry:entry]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView=[tableView cellForRowAtIndexPath:path]; sheet.popoverPresentationController.sourceRect=sheet.popoverPresentationController.sourceView.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}
- (void)refreshProfiles {
    if (![self current] || self.busyKind || !self.account.length) return;
    NSMutableArray *pending=[NSMutableArray new];
    for (NSDictionary *entry in self.draft) {
        NSError *cooldown=nil;
        if (!DY778FansLibraryCachedProfile(entry,self.account,&cooldown) && !cooldown) [pending addObject:entry];
    }
    self.busyKind=@"profiles"; self.queue=pending; self.index=0; NSUInteger generation=++self.generation;
    [self nextProfile:generation];
}
- (void)nextProfile:(NSUInteger)generation {
    if (generation!=self.generation || ![self current] || ![self.busyKind isEqual:@"profiles"]) return;
    if (self.index>=self.queue.count) { self.busyKind=nil; self.queue=nil; self.status=@"資料已更新；修改主播列表後請儲存"; [self updateStatus]; return; }
    NSDictionary *entry=self.queue[self.index];
    self.status=[NSString stringWithFormat:@"更新資料 %lu/%lu",(unsigned long)self.index,(unsigned long)self.queue.count]; [self updateStatus];
    __weak typeof(self) weakSelf=self;
    NSUInteger itemIndex=self.index;
    [self.service resolveLibraryEntry:entry enabled:^BOOL { return generation==weakSelf.generation && [weakSelf current]; } completion:^(id value,NSError *error) {
        DY778FansLibraryEditor *self=weakSelf; if (!self || generation!=self.generation || self.index!=itemIndex || ![self current] || ![self.busyKind isEqual:@"profiles"]) return;
        NSInteger blockingCode=DY778RadarLookupBlockingErrorCode(error);
        if (blockingCode) {
            [self stop];
            self.status=blockingCode==429 ? @"請求較頻繁，資料更新已暫停；已有資料繼續保留" : blockingCode==-999 ? @"資料更新已暫停，已有資料繼續保留" : @"登入狀態暫不可用，資料更新已暫停；已有資料繼續保留";
            [self updateStatus]; return;
        }
        if ([value isKindOfClass:NSDictionary.class] && !error) {
            NSMutableDictionary *merged=[value mutableCopy];
            for (NSDictionary *old in self.draft) if ([old[@"id"] isEqual:entry[@"id"]]) { merged[@"enabled"]=old[@"enabled"] ?: @YES; break; }
            [self replaceEntry:merged];
        }
        self.index++; dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.9*NSEC_PER_SEC)),dispatch_get_main_queue(),^{ [weakSelf nextProfile:generation]; });
    }];
}
- (void)beginBatch:(NSArray *)items {
    if (![self current] || !self.account.length || !items.count) return; [self stop]; self.busyKind=@"batch"; self.queue=items;
    self.index=0; self.added=0; self.duplicates=0; self.failed=0; self.seenInputs=[NSMutableSet new]; self.failures=[NSMutableArray new]; self.failedItems=[NSMutableArray new];
    self.progressToken=NSUUID.UUID.UUIDString; NSUInteger generation=++self.generation; __weak typeof(self) weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.35*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        if (generation!=weakSelf.generation || ![weakSelf current]) return;
        DY778BeginProgressToast(@"fans-library",weakSelf.progressToken,[NSString stringWithFormat:@"新增中 0/%lu",(unsigned long)items.count],^{ [weakSelf pause]; });
        [weakSelf nextBatch:generation];
    });
}
- (void)batchProgress {
    self.status=[NSString stringWithFormat:@"新增中 %lu/%lu",(unsigned long)self.index,(unsigned long)self.queue.count];
    __weak typeof(self) weakSelf=self;
    DY778ShowProgressToast(@"fans-library",self.progressToken,self.status,^{ [weakSelf pause]; }); [self updateStatus];
}
- (void)nextBatch:(NSUInteger)generation {
    if (generation!=self.generation || ![self current] || ![self.busyKind isEqual:@"batch"]) return;
    [self batchProgress];
    if (self.index>=self.queue.count) {
        self.status=[NSString stringWithFormat:@"新增完成：新增 %lu · 重複 %lu · 失敗 %lu",(unsigned long)self.added,(unsigned long)self.duplicates,(unsigned long)self.failed];
        self.busyKind=nil; self.queue=nil;
        DY778FinishProgressToast(@"fans-library",self.progressToken,self.status,self.added>0 || self.failed==0); self.progressToken=nil;
        [self rebuild]; [self updateStatus];
        if (self.failures.count) {
            NSString *detail=[[self.failures subarrayWithRange:NSMakeRange(0,MIN((NSUInteger)12,self.failures.count))] componentsJoinedByString:@"\n"];
            UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"部分主播未新增" message:[detail stringByAppendingString:@"\n已新增的主播保留在草稿，點擊儲存後生效。可重試未新增項，或使用 UID、主頁連結重新新增。"] preferredStyle:UIAlertControllerStyleAlert];
            alert.overrideUserInterfaceStyle=DY778InterfaceStyle(); alert.view.tintColor=DY778Accent();
            NSArray *retry=[self.failedItems copy]; __weak typeof(self) weakSelf=self;
            [alert addAction:[UIAlertAction actionWithTitle:@"重試未新增項" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [weakSelf beginBatch:retry]; }]];
            [alert addAction:[UIAlertAction actionWithTitle:@"複製未新增項" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                NSMutableArray *lines=[NSMutableArray new];
                for (NSDictionary *item in retry) [lines addObject:[item[@"mode"] integerValue]==1 ? [@"UID:" stringByAppendingString:item[@"input"]] : item[@"input"]];
                UIPasteboard.generalPasteboard.string=[lines componentsJoinedByString:@"\n"]; DY778SuccessToast(@"未新增項已複製");
            }]];
            [alert addAction:[UIAlertAction actionWithTitle:@"繼續編輯" style:UIAlertActionStyleCancel handler:nil]];
            [self presentViewController:alert animated:YES completion:nil];
        }
        return;
    }
    NSDictionary *item=self.queue[self.index]; NSString *input=item[@"input"]; BOOL duplicate=[self.seenInputs containsObject:item[@"key"]];
    [self.seenInputs addObject:item[@"key"]];
    if (!duplicate && [item[@"mode"] integerValue]==0) {
        NSString *handle=[input hasPrefix:@"@"] ? [input substringFromIndex:1] : input;
        duplicate=DY778FansEntryDuplicate(self.draft,@{@"handle":handle});
    }
    if (duplicate || self.draft.count>=300) {
        if (duplicate) self.duplicates++; else { self.failed++; [self.failedItems addObject:item]; [self.failures addObject:[NSString stringWithFormat:@"第 %lu 行：主播庫已達 300 位",(unsigned long)self.index+1]]; }
        self.index++; dispatch_async(dispatch_get_main_queue(),^{ [self nextBatch:generation]; }); return;
    }
    __weak typeof(self) weakSelf=self;
    NSUInteger itemIndex=self.index;
    [DY778RadarApi resolveInput:input mode:(DY778RadarLookupMode)[item[@"mode"] integerValue] owner:self.networkOwner completion:^(id value,NSError *error) {
        DY778FansLibraryEditor *self=weakSelf; if (!self || generation!=self.generation || self.index!=itemIndex || ![self current] || ![self.busyKind isEqual:@"batch"]) return;
        if ([value isKindOfClass:NSDictionary.class] && !error) {
            NSMutableDictionary *entry=[value mutableCopy]; entry[@"id"]=[@"uid:" stringByAppendingString:entry[@"uid"] ?: @""];
            entry[@"avatarURL"]=entry[@"avatar"] ?: entry[@"avatarURL"] ?: @""; entry[@"roomID"]=entry[@"roomID"] ?: @"0"; entry[@"enabled"]=@YES;
            NSArray *clean=DY778FansLibraryNormalize(@[entry],&error);
            if (!clean.count && !error) error=DY778FansError(404,@"主播資料不完整，請稍後重試");
            if (clean.count && !error) {
                entry=[clean.firstObject mutableCopy];
                if (DY778FansEntryDuplicate(self.draft,entry)) self.duplicates++;
                else { [self.draft addObject:entry]; self.added++; self.dirty=YES; DY778FansLibraryCacheProfile(entry,self.account,entry,nil); }
            }
        } else if (!error) error=DY778FansError(404,@"暫未找到有效的主播資料");
        if (error) { self.failed++; [self.failedItems addObject:item]; [self.failures addObject:[NSString stringWithFormat:@"第 %lu 行：%@",(unsigned long)self.index+1,error.localizedDescription ?: @"未能解析"]]; }
        self.index++;
        if (DY778RadarLookupBlockingErrorCode(error)) {
            for (; self.index<self.queue.count; self.index++) {
                self.failed++; [self.failedItems addObject:self.queue[self.index]];
                [self.failures addObject:[NSString stringWithFormat:@"第 %lu 行：查詢已暫停，尚未嘗試",(unsigned long)self.index+1]];
            }
        }
        [self batchProgress];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.9*NSEC_PER_SEC)),dispatch_get_main_queue(),^{ [weakSelf nextBatch:generation]; });
    }];
}
- (void)save {
    if (![self current]) { DY778Toast(@"帳號已變化，請返回後重新開啟主播庫"); return; }
    [self stop]; [self rebuild]; [self updateStatus]; NSError *error=nil;
    if (!DY778FansLibrarySave(self.draft,self.account,&error)) { self.status=error.localizedDescription ?: @"暫時無法儲存主播庫"; [self updateStatus]; DY778Toast(self.status); return; }
    DY778SuccessToast(@"主播庫已儲存");
    if (self.navigationController.viewControllers.count>1) [self.navigationController popViewControllerAnimated:YES];
    else [self dismissViewControllerAnimated:YES completion:nil];
}
@end
UIViewController *DY778FansLibraryController(void) { return [DY778FansLibraryEditor new]; }
