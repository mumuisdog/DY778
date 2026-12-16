// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778Core.h"
#import "DY778RadarUI.h"
#import "DY778RadarApi.h"
#import "DY778AccountScope.h"
@interface DY778RadarPeoplePicker () <UISearchResultsUpdating, UISearchControllerDelegate>
@property(nonatomic, copy) NSString *account;
@property(nonatomic, copy) NSString *requestOwner;
@property(nonatomic, strong) NSMutableArray<NSDictionary *> *friends;
@property(nonatomic, strong) NSMutableDictionary<NSString *, NSDictionary *> *selected;
@property(nonatomic, strong) UISegmentedControl *mode;
@property(nonatomic, strong) UISearchController *search;
@property(nonatomic, strong) UIActivityIndicatorView *spinner;
@property(nonatomic) BOOL closing;
@property(nonatomic) BOOL loading;
@property(nonatomic) BOOL resolving;
@property(nonatomic) BOOL loaded;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) NSUInteger accountGeneration;
@property(nonatomic, copy) NSString *loadError;
@property(nonatomic, strong) NSError *lastLoadError;
@property(nonatomic, strong) NSDictionary *resolved;
@property(nonatomic) DY778RadarLookupMode lookupMode;
@property(nonatomic, strong) UIBarButtonItem *doneButton;
@end
@implementation DY778RadarPeoplePicker
- (void)viewDidLoad {
    [super viewDidLoad]; self.title = @"選擇關注對象"; self.account = DY778RadarStore.shared.accountID;
    self.accountGeneration = DY778AccountScopeGeneration();
    self.requestOwner = [@"DY778Radar.Picker." stringByAppendingString:NSUUID.UUID.UUIDString];
    self.friends = [NSMutableArray array]; self.selected = [NSMutableDictionary dictionary];
    self.doneButton = [[UIBarButtonItem alloc] initWithTitle:@"確定" style:UIBarButtonItemStyleDone target:self action:@selector(confirm)];
    self.navigationItem.rightBarButtonItem = self.doneButton;
    self.search = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.search.hidesNavigationBarDuringPresentation = NO; self.search.delegate = self;
    self.search.obscuresBackgroundDuringPresentation = NO; self.search.searchResultsUpdater = self;
    self.search.searchBar.placeholder = @"搜尋備註 / 暱稱 / 抖音號";
    self.navigationItem.searchController = self.search; self.definesPresentationContext = YES;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.mode = [[UISegmentedControl alloc] initWithItems:@[@"多選", @"單選"]]; self.mode.selectedSegmentIndex = 0;
    [self.mode addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
    self.mode.selectedSegmentTintColor = DY778RadarButtonColor();
    [self.mode setTitleTextAttributes:@{NSForegroundColorAttributeName: DY778AccentForeground()} forState:UIControlStateSelected];
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 360, 130)];
    UILabel *hint = DY778RadarLabel(@"點擊即可確認新增；也可繼續多選後批次新增。支援搜尋備註、暱稱和抖音號。", 14, UIFontWeightRegular);
    hint.textColor = UIColor.secondaryLabelColor;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[self.mode, hint]];
    stack.axis = UILayoutConstraintAxisVertical; stack.spacing = 12; stack.translatesAutoresizingMaskIntoConstraints = NO; [header addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[[stack.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:20], [stack.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-20], [stack.topAnchor constraintEqualToAnchor:header.topAnchor constant:12], [stack.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-12], [self.mode.heightAnchor constraintGreaterThanOrEqualToConstant:36]]];
    self.tableView.tableHeaderView = header;
    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium]; self.spinner.color = DY778RadarAccent();
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(interrupted) name:UIApplicationWillResignActiveNotification object:nil];
    [self loadFriends]; [self selectionChanged];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.isMovingFromParentViewController || self.navigationController.isBeingDismissed) [self interrupted];
}
- (void)interrupted {
    self.generation++; self.loading = NO; self.resolving = NO; [self.spinner stopAnimating];
    [DY778RadarNetwork.shared cancelOwner:self.requestOwner];
    if (!self.loaded) self.loadError = @"載入已暫停，點擊繼續";
    [self.tableView reloadData];
}
- (void)refresh {
    if (!self.isViewLoaded) return;
    if (!DY778AccountScopeMatches(self.account,self.accountGeneration)) {
        [self interrupted]; [self.friends removeAllObjects]; [self.selected removeAllObjects];
        self.resolved = nil; self.loaded = NO; self.loadError = @"帳號已切換，請返回後重新開啟";
    }
    [self selectionChanged];
}
- (BOOL)checkAccount:(NSString *)account {
    if (!DY778AccountScopeMatches(self.account,self.accountGeneration)) { [self refresh]; return NO; }
    return [super checkAccount:account];
}
- (void)selectionChanged {
    self.doneButton.title = [NSString stringWithFormat:@"確定 (%lu)", (unsigned long)self.selected.count];
    self.doneButton.enabled = self.selected.count > 0; [self.tableView reloadData];
}
- (NSArray *)visibleFriends {
    NSString *query = [self.search.searchBar.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!query.length) return self.friends;
    return [self.friends filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary *user, NSDictionary *bindings) {
        return [DY778RadarPersonSearchText(user) localizedCaseInsensitiveContainsString:query];
    }]];
}
- (void)updateSearchResultsForSearchController:(UISearchController *)searchController { [self.tableView reloadData]; }
- (void)modeChanged {
    if (self.mode.selectedSegmentIndex == 1 && self.selected.count > 1) {
        NSString *first = [self.selected.allKeys sortedArrayUsingSelector:@selector(compare:)].firstObject;
        NSDictionary *keep = self.selected[first]; [self.selected removeAllObjects]; self.selected[first] = keep;
    }
    [self selectionChanged];
}
- (void)loadFriends {
    if (self.loading || ![self checkAccount:self.account]) return;
    self.loading = YES; self.loadError = nil; self.lastLoadError = nil;
    [self.spinner startAnimating]; [self.tableView reloadData];
    NSUInteger generation = self.generation; __weak typeof(self) weakSelf = self;
    [DY778RadarApi friendsForOwner:self.requestOwner completion:^(id users, NSError *error) {
        typeof(self) self = weakSelf; if (!self || self.generation != generation) return;
        self.loading = NO; [self.spinner stopAnimating];
        if (!DY778AccountScopeMatches(self.account,self.accountGeneration) || ![self.account isEqual:DY778RadarStore.shared.accountID]) { [self refresh]; return; }
        if (error) { self.loadError = error.localizedDescription; self.lastLoadError = error; [self.tableView reloadData]; return; }
        self.loaded = YES;
        self.friends = [users mutableCopy];
        for (NSUInteger i = 0; i < self.friends.count; i++) {
            NSDictionary *profile = self.friends[i], *saved = [DY778RadarStore.shared target:profile[@"uid"]];
            if (saved[@"note"]) { NSMutableDictionary *copy = [profile mutableCopy]; copy[@"note"] = saved[@"note"]; self.friends[i] = copy; }
            if (saved) {
                NSMutableDictionary *identity = [NSMutableDictionary dictionary];
                for (NSString *key in @[@"remark", @"name", @"handle", @"avatar"]) if (profile[key] && (![key isEqual:@"avatar"] || DY778RadarString(profile[key]).length)) identity[key] = profile[key];
                [DY778RadarStore.shared updateTarget:profile[@"uid"] values:identity];
            }
        }
        [self.tableView reloadData];
    }];
}
- (void)showFailure:(NSError *)error retryFriends:(BOOL)retry {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:retry ? @"好友載入未完成" : @"查詢未完成"
        message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle = DY778RadarStyle(); alert.view.tintColor = DY778RadarAccent();
    if (retry) [alert addAction:[UIAlertAction actionWithTitle:@"重新載入" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { [self loadFriends]; }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"關閉" style:UIAlertActionStyleCancel handler:nil]];
    [DY778RadarTopController(self) presentViewController:alert animated:YES completion:nil];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }
- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section { return section == 1 && !self.resolved ? 0.01 : UITableViewAutomaticDimension; }
- (CGFloat)tableView:(UITableView *)tableView heightForFooterInSection:(NSInteger)section { return section == 1 && !self.resolved ? 0.01 : UITableViewAutomaticDimension; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section == 0 ? 3 : section == 1 ? (self.resolved ? 1 : 0) : self.visibleFriends.count + 1;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"非互關也可以新增";
    if (section == 1) return self.resolved ? @[@"抖音號查詢結果", @"使用者 UID 查詢結果", @"主頁分享連結查詢結果"][self.lookupMode] : nil;
    return self.search.searchBar.text.length ? [NSString stringWithFormat:@"匹配 %lu 人 · 已載入 %lu 人", (unsigned long)self.visibleFriends.count, (unsigned long)self.friends.count] :
        [NSString stringWithFormat:@"互關好友 · 已載入 %lu 人", (unsigned long)self.friends.count];
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return section == 2 ? @"讀取抖音本地聯絡人中的互關關係。列表未更新時，可先開啟抖音訊息頁，再返回點擊重新整理；已選內容會保留。" : nil;
}
- (UITableViewCell *)profileCell:(NSDictionary *)profile {
    BOOL existing = [DY778RadarStore.shared target:profile[@"uid"]] != nil;
    BOOL chosen = self.selected[profile[@"uid"]] != nil;
    NSString *detail = [NSString stringWithFormat:@"抖音號：%@%@", DY778RadarString(profile[@"handle"]).length ? profile[@"handle"] : @"未提供", existing ? @" · 已新增" : @""];
    if (![DY778RadarDisplayName(profile) isEqual:profile[@"name"]] && DY778RadarString(profile[@"name"]).length)
        detail = [NSString stringWithFormat:@"暱稱：%@\n%@", profile[@"name"], detail];
    UITableViewCell *cell = DY778RadarPersonCell(profile, detail, NO);
    cell.accessoryType = chosen || existing ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    cell.tintColor = DY778RadarAccent(); cell.contentView.alpha = existing ? 0.5 : 1;
    cell.accessibilityTraits = UIAccessibilityTraitButton | (chosen ? UIAccessibilityTraitSelected : 0);
    return cell;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section == 0) {
        NSArray *titles = @[@"抖音號", @"使用者 UID", @"主頁分享連結"];
        NSArray *details = @[@"輸入主頁顯示的完整抖音號，核驗資料後選擇", @"輸入使用者的數字 UID，直接查詢主頁資料", @"貼上對方主頁長短連結或完整分享文案"];
        BOOL active = self.resolving && path.row == self.lookupMode;
        UITableViewCell *cell = DY778RadarCell(active ? @"正在查詢…" : titles[path.row], details[path.row], path.row == DY778RadarLookupProfileLink ? @"link" : @"magnifyingglass", !self.resolving);
        if (active) {
            UIActivityIndicatorView *indicator = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
            indicator.color = DY778RadarAccent(); [indicator startAnimating]; cell.accessoryView = indicator;
        }
        return cell;
    }
    if (path.section == 1) return [self profileCell:self.resolved];
    NSArray *visible = self.visibleFriends;
    if ((NSUInteger)path.row < visible.count) return [self profileCell:visible[(NSUInteger)path.row]];
    NSString *title = self.loading ? @"正在載入好友…" : self.loadError.length ? @"載入未完成，查看詳情" : self.friends.count ? @"重新整理互關好友" : @"暫未讀取到好友，點此重新整理";
    UITableViewCell *cell = DY778RadarCell(title, self.loadError, self.loading ? nil : @"person.2", NO);
    if (self.loading) cell.accessoryView = self.spinner;
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES]; if (![self checkAccount:self.account]) return;
    if (path.section == 0) { if (!self.resolving) [self inputMode:(DY778RadarLookupMode)path.row]; return; }
    NSArray *visible = self.visibleFriends;
    if (path.section == 2 && (NSUInteger)path.row >= visible.count) { if (self.lastLoadError) [self showFailure:self.lastLoadError retryFriends:YES]; else [self loadFriends]; return; }
    NSDictionary *profile = path.section == 1 ? self.resolved : visible[(NSUInteger)path.row];
    NSString *uid = profile[@"uid"]; if ([DY778RadarStore.shared target:uid]) return;
    NSDictionary *previous = self.selected.copy;
    BOOL adding = self.selected[uid] == nil;
    if (!adding) [self.selected removeObjectForKey:uid];
    else {
        if (self.mode.selectedSegmentIndex == 1) [self.selected removeAllObjects];
        if (self.selected.count + DY778RadarStore.shared.targets.count >= 20) { DY778RadarMessage(DY778RadarTopController(self), @"已到數量上限", @"最多留意 20 人，請先取消部分選擇或移除已有對象。"); return; }
        self.selected[uid] = profile;
    }
    [self selectionChanged];
    if (adding) [self confirmSelectionPrompt:previous];
}
- (void)confirmSelectionPrompt:(NSDictionary *)previous {
    [self.view endEditing:YES];
    NSMutableArray *names = [NSMutableArray array];
    for (NSString *uid in [self.selected.allKeys sortedArrayUsingSelector:@selector(compare:)]) [names addObject:DY778RadarDisplayName(self.selected[uid])];
    NSString *who = names.count > 4 ? [NSString stringWithFormat:@"%@ 等 %lu 人", [[names subarrayWithRange:NSMakeRange(0, 4)] componentsJoinedByString:@"、"], (unsigned long)names.count] : [names componentsJoinedByString:@"、"];
    NSString *message = [NSString stringWithFormat:@"將留意 %@ 的獲讚、關注、粉絲和喜歡變化。僅在你使用抖音時檢測，首次讀取建立基線。", who];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:names.count > 1 ? @"新增這些關注對象？" : @"特別關注此人？" message:message preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle = DY778RadarStyle(); alert.view.tintColor = DY778RadarAccent();
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:names.count > 1 ? @"全部新增" : @"新增關注對象" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [weakAlert dismissViewControllerAnimated:YES completion:^{ [self confirm]; }];
    }]];
    if (self.mode.selectedSegmentIndex == 0) [alert addAction:[UIAlertAction actionWithTitle:@"繼續多選" style:UIAlertActionStyleDefault handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消選擇" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) { self.selected = [previous mutableCopy]; [self selectionChanged]; }]];
    UIViewController *presenter = DY778RadarTopController(self);
    [presenter presentViewController:alert animated:YES completion:nil];
}
- (void)inputMode:(DY778RadarLookupMode)mode {
    [self.view endEditing:YES];
    NSArray *titles = @[@"透過抖音號新增", @"透過使用者 UID 新增", @"透過主頁分享連結新增"];
    NSArray *messages = @[@"請輸入主頁中顯示的完整抖音號，不是暱稱。純數字抖音號也可使用此入口。", @"請輸入該使用者的數字 UID。查到主頁資料後，請核對暱稱再選擇。", @"請從對方主頁複製分享連結，支援長連結、短連結和包含連結的分享文案。"];
    NSArray *placeholders = @[@"輸入完整抖音號", @"輸入數字使用者 UID", @"貼上主頁連結或分享文案"];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:titles[mode] message:messages[mode] preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle = DY778RadarStyle(); alert.view.tintColor = DY778RadarAccent();
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) { field.placeholder = placeholders[mode]; field.keyboardType = mode == DY778RadarLookupUID ? UIKeyboardTypeNumberPad : UIKeyboardTypeDefault; field.autocorrectionType = UITextAutocorrectionTypeNo; field.autocapitalizationType = UITextAutocapitalizationTypeNone; field.clearButtonMode = UITextFieldViewModeWhileEditing; }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"查詢" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *input = weakAlert.textFields.firstObject.text ?: @"";
        [weakAlert dismissViewControllerAnimated:YES completion:^{ [self resolveInput:input mode:mode]; }];
    }]];
    [DY778RadarTopController(self) presentViewController:alert animated:YES completion:nil];
}
- (void)resolveInput:(NSString *)input mode:(DY778RadarLookupMode)mode {
    if (![self checkAccount:self.account] || self.closing) return;
    self.lookupMode = mode; self.resolving = YES; self.resolved = nil; [self.tableView reloadData]; NSUInteger generation = self.generation;
    __weak typeof(self) weakSelf = self;
    [DY778RadarApi resolveInput:input mode:mode owner:self.requestOwner completion:^(id profile, NSError *error) {
        typeof(self) self = weakSelf; if (!self || generation != self.generation) return;
        self.resolving = NO;
        if (![self checkAccount:self.account] || self.closing || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) { [self.tableView reloadData]; return; }
        if (error) { [self.tableView reloadData]; if (error.code != NSURLErrorCancelled) [self showFailure:error retryFriends:NO]; return; }
        self.resolved = profile; [self.tableView reloadData];
        [self.tableView scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:1] atScrollPosition:UITableViewScrollPositionMiddle animated:YES];
    }];
}
- (void)confirm {
    if (self.closing || ![self checkAccount:self.account] || !self.selected.count) return;
    NSError *error;
    if (![DY778RadarStore.shared addProfiles:self.selected.allValues error:&error]) { DY778RadarMessage(DY778RadarTopController(self), @"無法新增", error.localizedDescription); return; }
    self.closing = YES; [self interrupted];
    // 返回前先收起搜索，避免在上一页残留浮层。
    if (self.search.active) self.search.active = NO;
    else if (!self.search.isBeingDismissed) [self finishClosing];
}
- (void)didDismissSearchController:(UISearchController *)searchController { if (self.closing) [self finishClosing]; }
- (void)finishClosing {
    if (self.navigationController.topViewController == self) [self.navigationController popViewControllerAnimated:YES];
}

@end
