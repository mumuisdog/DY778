// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778Core.h"
#import "DY778RadarUI.h"
static NSDictionary *DY778RadarRecordPerson(NSDictionary *record) {
    return [DY778RadarStore.shared target:record[@"person"][@"uid"]] ?: record[@"person"];
}
static NSString *DY778RadarChangeText(NSArray *changes) {
    NSMutableArray *lines = [NSMutableArray array];
    for (NSDictionary *change in changes) {
        long long delta = [change[@"delta"] longLongValue];
        [lines addObject:[NSString stringWithFormat:@"%@  %@ → %@（%@%lld）", DY778RadarMetricName(change[@"key"]), change[@"before"], change[@"after"], delta > 0 ? @"+" : @"", delta]];
    }
    return [lines componentsJoinedByString:@"\n"];
}
@interface DY778RadarHistoryController () <UISearchResultsUpdating>
@property(nonatomic, copy) NSString *account;
@property(nonatomic, strong) UISegmentedControl *filter;
@property(nonatomic, strong) UISearchController *search;
@property(nonatomic, copy) NSArray<NSDictionary *> *items;
@end
@implementation DY778RadarHistoryController
- (void)viewDidLoad {
    [super viewDidLoad]; self.title = @"動態檔案"; self.account = DY778RadarStore.shared.accountID;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"清空" style:UIBarButtonItemStylePlain target:self action:@selector(clear)];
    self.filter = [[UISegmentedControl alloc] initWithItems:@[@"全部", @"喜歡作品", @"數值變化", @"簡介變化"]]; self.filter.selectedSegmentIndex = 0;
    self.filter.selectedSegmentTintColor = DY778RadarButtonColor();
    [self.filter setTitleTextAttributes:@{NSForegroundColorAttributeName: DY778AccentForeground()} forState:UIControlStateSelected];
    [self.filter addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 360, 64)];
    self.filter.translatesAutoresizingMaskIntoConstraints = NO; [header addSubview:self.filter];
    [NSLayoutConstraint activateConstraints:@[[self.filter.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:20], [self.filter.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-20], [self.filter.topAnchor constraintEqualToAnchor:header.topAnchor constant:12], [self.filter.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-12], [self.filter.heightAnchor constraintGreaterThanOrEqualToConstant:36]]];
    self.tableView.tableHeaderView = header;
    self.search = [[UISearchController alloc] initWithSearchResultsController:nil]; self.search.searchResultsUpdater = self;
    self.search.obscuresBackgroundDuringPresentation = NO; self.search.searchBar.placeholder = @"搜尋對象、作品或簡介內容";
    self.navigationItem.searchController = self.search; self.definesPresentationContext = YES;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:DY778RadarStoreChanged object:nil];
}
- (void)refresh {
    if (!self.isViewLoaded) return;
    NSString *query = self.search.searchBar.text ?: @"";
    NSMutableArray *items = [NSMutableArray array];
    if ([self.account isEqual:DY778RadarStore.shared.accountID]) for (NSDictionary *record in DY778RadarStore.shared.records) {
        if (self.personID.length && ![record[@"person"][@"uid"] isEqual:self.personID]) continue;
        if (self.filter.selectedSegmentIndex == 1 && ![record[@"kind"] isEqual:@"like"]) continue;
        if (self.filter.selectedSegmentIndex == 2 && ![record[@"kind"] isEqual:@"counts"]) continue;
        if (self.filter.selectedSegmentIndex == 3 && ![record[@"kind"] isEqual:@"signature"]) continue;
        NSString *searchable = [NSString stringWithFormat:@"%@ %@ %@ %@ %@ %@", DY778RadarPersonSearchText(DY778RadarRecordPerson(record)), DY778RadarPersonSearchText(record[@"person"]), record[@"video"][@"author"] ?: @"", record[@"video"][@"text"] ?: @"", record[@"before"] ?: @"", record[@"after"] ?: @""];
        if (query.length && ![searchable localizedCaseInsensitiveContainsString:query]) continue;
        [items addObject:record];
    }
    self.items = items; [super refresh];
}
- (void)updateSearchResultsForSearchController:(UISearchController *)searchController { [self refresh]; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return MAX(1, self.items.count); }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section { return @"記錄時間為發現時間。左滑可單獨刪除，點擊查看完整內容並複製。簡介支援搜尋修改前後原文。"; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    if (!self.items.count) return DY778RadarCell(@"這裡還沒有動態", @"檢測到變化後會顯示在這裡；首次檢測僅建立基線。", @"tray", NO);
    NSDictionary *r = self.items[(NSUInteger)path.row]; BOOL like = [r[@"kind"] isEqual:@"like"];
    BOOL signature = [r[@"kind"] isEqual:@"signature"];
    NSString *title = [NSString stringWithFormat:@"%@ · %@", DY778RadarDisplayName(DY778RadarRecordPerson(r)), like ? @"喜歡列表新發現" : signature ? @"簡介變化" : @"數值變化"];
    NSString *body = like ? [NSString stringWithFormat:@"%@\n%@", DY778RadarString(r[@"video"][@"author"]).length ? [@"@" stringByAppendingString:r[@"video"][@"author"]] : @"作者未提供", DY778RadarString(r[@"video"][@"text"]).length ? r[@"video"][@"text"] : @"無作品文案"] : DY778RadarChangeText(r[@"changes"]);
    if (signature) body = [NSString stringWithFormat:@"修改前：%@\n修改後：%@", DY778RadarSignatureText(r[@"before"]), DY778RadarSignatureText(r[@"after"])];
    if (body.length > 150) body = [[body substringWithRange:[body rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, 150)]] stringByAppendingString:@"…"];
    NSMutableDictionary *identity = [DY778RadarRecordPerson(r) mutableCopy];
    identity[@"name"] = title; [identity removeObjectsForKeys:@[@"remark", @"note"]];
    return DY778RadarPersonCell(identity, [NSString stringWithFormat:@"%@\n%@", DY778RadarDateText([r[@"timestamp"] doubleValue]), body], YES);
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES]; if (!self.items.count || ![self checkAccount:self.account]) return;
    DY778RadarRecordController *detail = [DY778RadarRecordController new]; detail.record = self.items[(NSUInteger)path.row];
    [self.navigationController pushViewController:detail animated:YES];
}
- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)path {
    if (!self.items.count) return nil;
    NSString *recordID = self.items[(NSUInteger)path.row][@"id"];
    UIContextualAction *remove = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"刪除" handler:^(UIContextualAction *action, UIView *view, void (^completion)(BOOL)) {
        if (![self checkAccount:self.account]) { completion(NO); return; }
        [DY778RadarStore.shared deleteRecord:recordID]; completion(YES);
    }];
    remove.image = [UIImage systemImageNamed:@"trash"]; return [UISwipeActionsConfiguration configurationWithActions:@[remove]];
}
- (void)clear {
    if (![self checkAccount:self.account]) return;
    DY778RadarConfirm(self, @"清空全部動態檔案？", @"目前帳號的所有記錄都會被刪除，包括篩選結果之外的記錄。監控基線保留。", @"全部清空", ^{ if ([self checkAccount:self.account]) [DY778RadarStore.shared clearRecords]; });
}
@end

@interface DY778RadarRecordController ()
@property(nonatomic, copy) NSString *account;
@property(nonatomic, copy) NSArray<NSDictionary *> *fields;
@end
@implementation DY778RadarRecordController
- (void)viewDidLoad {
    [super viewDidLoad]; self.account = DY778RadarStore.shared.accountID;
    BOOL signature = [self.record[@"kind"] isEqual:@"signature"];
    self.title = [self.record[@"kind"] isEqual:@"like"] ? @"作品詳情" : signature ? @"簡介變化詳情" : @"變化詳情";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"刪除" style:UIBarButtonItemStylePlain target:self action:@selector(deleteRecord)];
    NSMutableArray *fields = [NSMutableArray array];
    NSDictionary *person = DY778RadarRecordPerson(self.record), *video = self.record[@"video"];
    [fields addObject:@{@"title": @"關注對象", @"value": DY778RadarDisplayName(person)}];
    [fields addObject:@{@"title": @"對象抖音號", @"value": DY778RadarString(person[@"handle"])}];
    [fields addObject:@{@"title": @"發現時間", @"value": DY778RadarDateText([self.record[@"timestamp"] doubleValue])}];
    if (video) {
        for (NSArray *pair in @[@[@"作者", @"author"], @[@"作者抖音號", @"authorHandle"], @[@"作品文案", @"text"], @[@"作品連結", @"url"], @[@"作品 ID", @"id"]])
            [fields addObject:@{@"title": pair[0], @"value": DY778RadarString(video[pair[1]])}];
        if ([video[@"publishedAt"] doubleValue] > 0) [fields addObject:@{@"title": @"作品發布時間", @"value": DY778RadarDateText([video[@"publishedAt"] doubleValue])}];
    } else if (signature) {
        [fields addObject:@{@"title": @"修改前的簡介", @"value": self.record[@"before"], @"signature": @YES}];
        [fields addObject:@{@"title": @"修改後的簡介", @"value": self.record[@"after"], @"signature": @YES}];
    } else [fields addObject:@{@"title": @"數值變化", @"value": DY778RadarChangeText(self.record[@"changes"])}];
    self.fields = fields;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return self.account.length && [self.account isEqual:DY778RadarStore.shared.accountID] ? 2 : 0; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section == 0 ? self.fields.count : self.record[@"video"] ? 2 : 1; }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section != 1) return @"點擊任意欄位複製其內容。";
    if ([self.record[@"kind"] isEqual:@"signature"]) return @"發現時間不等於實際修改時間。空簡介表示對方清空了內容，點擊會清空剪貼簿；複製全部用（空簡介）標明。介面未返回簡介不會記為清空。";
    if (!self.record[@"video"]) return @"關注、粉絲或獲讚變化可能來自多種原因，以抖音實際展示為準。";
    return [self.record[@"uncertain"] boolValue] ? @"兩次檢測間列表跨度較大，此條記錄表示新發現的作品，無法確認實際點讚時間。作品若已刪除或變為私密，連結可能無法開啟。" : @"發現時間不等於點讚時間。作品刪除、取消喜歡或權限變化後，歷史資料仍會保留到清理時。";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section == 0) {
        NSDictionary *field = self.fields[(NSUInteger)path.row];
        if ([field[@"title"] isEqual:@"關注對象"]) return DY778RadarPersonCell(DY778RadarRecordPerson(self.record), @"關注對象 · 點擊複製名稱", NO);
        if ([field[@"title"] isEqual:@"作者"]) return DY778RadarPersonCell(@{@"name": DY778RadarString(field[@"value"]), @"avatar": DY778RadarString(self.record[@"video"][@"authorAvatar"])}, @"作品作者 · 點擊複製名稱", NO);
        if ([field[@"signature"] boolValue]) return DY778RadarCell(field[@"title"], DY778RadarSignatureText(field[@"value"]), @"doc.on.doc", NO);
        return DY778RadarCell(field[@"title"], DY778RadarString(field[@"value"]).length ? field[@"value"] : @"未提供", @"doc.on.doc", NO);
    }
    if (self.record[@"video"] && path.row == 0) return DY778RadarCell(@"在抖音開啟作品", @"影片 / 圖文按原作品展示", @"play.circle.fill", YES);
    return DY778RadarCell(@"複製全部資料", nil, @"square.on.square", NO);
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES]; if (![self checkAccount:self.account]) return;
    if (path.section == 0) {
        NSDictionary *field = self.fields[(NSUInteger)path.row];
        if ([field[@"signature"] boolValue]) DY778RadarCopySignature(self, field[@"value"]);
        else DY778RadarCopy(self, field[@"value"]);
        return;
    }
    if (self.record[@"video"] && path.row == 0) { DY778RadarOpenVideo(self, self.record[@"video"][@"id"]); return; }
    NSMutableArray *lines = [NSMutableArray array]; for (NSDictionary *field in self.fields) [lines addObject:[NSString stringWithFormat:@"%@：%@", field[@"title"], [field[@"signature"] boolValue] ? DY778RadarSignatureText(field[@"value"]) : field[@"value"]]];
    DY778RadarCopy(self, [lines componentsJoinedByString:@"\n"]);
}
- (void)deleteRecord {
    if (![self checkAccount:self.account]) return;
    DY778RadarConfirm(self, @"刪除這條記錄？", @"不會影響對此人的後續檢測。", @"刪除", ^{
        if (![self checkAccount:self.account]) return;
        [DY778RadarStore.shared deleteRecord:self.record[@"id"]]; [self.navigationController popViewControllerAnimated:YES];
    });
}
@end
