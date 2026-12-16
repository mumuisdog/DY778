// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778RadarUI.h"
#import "DY778RadarNetwork.h"
#import "DY778RadarPolicy.h"
@interface DY778RadarSettingsController ()
@property(nonatomic, copy) NSArray *people;
@end
@implementation DY778RadarSettingsController
- (void)viewDidLoad {
    [super viewDidLoad]; self.title = DY778RadarName;
    if (self.navigationController.viewControllers.firstObject == self)
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"返回" style:UIBarButtonItemStylePlain target:self action:@selector(close)];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:DY778RadarStoreChanged object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateStatus) name:DY778RadarMonitorStatusChanged object:nil];
}
- (void)close { [self.navigationController dismissViewControllerAnimated:YES completion:nil]; }
- (void)refresh { self.people = DY778RadarStore.shared.targets; [super refresh]; [self updateStatus]; }
- (void)updateStatus {
    if (self.isViewLoaded && self.view.window) [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:0] withRowAnimation:UITableViewRowAnimationNone];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 4; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section == 0 ? 3 : section == 1 ? 1 : section == 2 ? MAX(1, self.people.count) : section == 3 ? 5 : 1; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @[@"檢測與提醒", @"新增關注對象", [NSString stringWithFormat:@"關注對象 · %lu / 20", (unsigned long)self.people.count], @"動態檔案"][(NSUInteger)section];
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) return [NSString stringWithFormat:@"%@\n只在抖音前景檢測；預設 300 秒，支援 30–300 秒。多人檢測會依次排隊；網路異常時自動減慢，不會補發背景期間的請求。", DY778RadarStore.shared.storageError.length ? DY778RadarStore.shared.storageError : DY778RadarMonitor.shared.status];
    if (section == 1) return @"可多選互關好友，也可輸入未互關使用者的抖音號，核對後新增。";
    if (section == 2) return @"獲讚指對方收到的讚；喜歡指對方點讚的作品。四項數量和個人簡介變化均會記錄並提醒；首次成功讀取僅建立基線。";
    if (section == 3) return @"僅儲存文字和作品連結，不下載影片。自動清理在抖音前景執行；清空檔案不會重置檢測基線。";
    return @"適配抖音 39.9.0 介面 · iOS 14 及以上";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    NSDictionary *options = DY778RadarStore.shared.options;
    if (path.section == 0) {
        if (path.row == 2) return DY778RadarCell(@"重新整理間隔", [NSString stringWithFormat:@"每 %.0f 秒 · 點擊自訂", DY778RadarInterval([options[@"interval"] doubleValue])], @"timer", YES);
        UITableViewCell *cell = DY778RadarCell(path.row == 0 ? @"特別關注" : @"動態提醒", path.row == 0 ? @"退到背景即暫停" : @"關閉彈窗仍會儲存動態", path.row == 0 ? @"waveform.path.ecg" : @"bell.badge", NO);
        UISwitch *toggle = [UISwitch new]; toggle.onTintColor = DY778RadarAccent(); toggle.tag = path.row;
        toggle.on = [options[path.row == 0 ? @"enabled" : @"alerts"] boolValue];
        toggle.accessibilityLabel = path.row == 0 ? @"特別關注" : @"動態提醒";
        [toggle addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle; cell.selectionStyle = UITableViewCellSelectionStyleNone; return cell;
    }
    if (path.section == 1) return DY778RadarCell(@"新增關注對象", @"單選、多選，確認後開始檢測", @"person.crop.circle.badge.plus", YES);
    if (path.section == 2) {
        if (!self.people.count) return DY778RadarCell(@"還沒有關注對象", @"從上方新增一位你想留意的人", @"person.2", NO);
        NSDictionary *person = self.people[(NSUInteger)path.row];
        NSDictionary *counts = person[@"counts"] ?: @{};
        NSString *(^number)(NSString *) = ^NSString *(NSString *key) { return [counts[key] stringValue] ?: @"—"; };
        NSString *detail = [NSString stringWithFormat:@"獲讚 %@ · 關注 %@\n粉絲 %@ · 喜歡 %@\n%@ · %@", number(@"received"), number(@"following"), number(@"followers"), number(@"likes"),
            [person[@"paused"] boolValue] ? @"已暫停" : DY778RadarString(person[@"status"]), DY778RadarDateText([person[@"checkedAt"] doubleValue])];
        return DY778RadarPersonCell(person, detail, YES);
    }
    if (path.section == 3) {
        if (path.row == 0) return DY778RadarCell(@"查看動態檔案", [NSString stringWithFormat:@"%lu 條 · 作品、數值與簡介變化", (unsigned long)DY778RadarStore.shared.records.count], @"clock.arrow.circlepath", YES);
        if (path.row == 1) return DY778RadarCell(@"自動清理", [options[@"retentionDays"] integerValue] ? [NSString stringWithFormat:@"保留最近 %@ 天", options[@"retentionDays"]] : @"不按時間清理，仍受條數上限約束", @"calendar.badge.clock", YES);
        if (path.row == 2) return DY778RadarCell(@"記錄上限", [NSString stringWithFormat:@"最多 %@ 條，超出自動移除最早記錄", options[@"recordLimit"]], @"tray.full", YES);
        if (path.row == 3) return DY778RadarCell(@"一鍵清空檔案", [NSString stringWithFormat:@"目前資料約 %@", [NSByteCountFormatter stringFromByteCount:(long long)DY778RadarStore.shared.storageBytes countStyle:NSByteCountFormatterCountStyleFile]], @"trash", NO);
        return DY778RadarCell(@"檢查到期對象", @"仍遵守 30 秒最短間隔", @"arrow.clockwise", NO);
    }
    return DY778RadarCell(@"目前狀態", DY778RadarMonitor.shared.status, @"info.circle", NO);
}
- (void)toggle:(UISwitch *)toggle {
    [DY778RadarStore.shared setOption:toggle.tag == 0 ? @"enabled" : @"alerts" value:@(toggle.on)];
    if (!toggle.on && toggle.tag == 1) DY778RadarDismissNotice();
}
- (void)editInterval {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"重新整理間隔" message:@"輸入 30–300 秒的整數。對象較多時，實際週期會包含排隊時間。" preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle = DY778RadarStyle(); alert.view.tintColor = DY778RadarAccent();
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) { field.keyboardType = UIKeyboardTypeNumberPad; field.text = [DY778RadarStore.shared.options[@"interval"] stringValue]; field.placeholder = @"預設 300 秒"; }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"儲存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSNumber *value = DY778RadarCount(weakAlert.textFields.firstObject.text);
        if (!value || value.integerValue < 30 || value.integerValue > 300) { dispatch_async(dispatch_get_main_queue(), ^{ DY778RadarMessage(self, @"間隔不合適", @"請輸入 30 到 300 之間的整數秒數。原設定已保留。"); }); return; }
        [DY778RadarStore.shared setOption:@"interval" value:value];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (path.section == 0 && path.row == 2) { [self editInterval]; return; }
    if (path.section == 1) {
        [DY778RadarMonitor.shared synchronizeAccount];
        if (!DY778RadarStore.shared.accountID.length) { DY778RadarMessage(self, @"請先登入", @"登入抖音後即可選擇好友或輸入抖音號。"); return; }
        [self.navigationController pushViewController:[DY778RadarPeoplePicker new] animated:YES]; return;
    }
    if (path.section == 2 && self.people.count) {
        DY778RadarPersonController *person = [DY778RadarPersonController new]; person.personID = self.people[(NSUInteger)path.row][@"uid"];
        [self.navigationController pushViewController:person animated:YES]; return;
    }
    if (path.section == 3) {
        if (path.row == 0) [self.navigationController pushViewController:[DY778RadarHistoryController new] animated:YES];
        if (path.row == 1) DY778RadarSheet(self, @"自動清理", @[@"保留 1 天", @"保留 7 天（預設）", @"保留 30 天", @"不按時間清理"], ^(NSUInteger index) { [DY778RadarStore.shared setOption:@"retentionDays" value:@[@1, @7, @30, @0][index]]; });
        if (path.row == 2) DY778RadarSheet(self, @"記錄條數上限", @[@"100 條", @"500 條（預設）", @"1,000 條"], ^(NSUInteger index) { [DY778RadarStore.shared setOption:@"recordLimit" value:@[@100, @500, @1000][index]]; });
        if (path.row == 3) DY778RadarConfirm(self, @"清空動態檔案？", @"這會刪除目前帳號的所有檔案。關注對象和檢測基線會保留。", @"全部清空", ^{ [DY778RadarStore.shared clearRecords]; });
        if (path.row == 4) { [DY778RadarMonitor.shared checkNow]; DY778RadarMessage(self, @"已安排檢測", @"到期對象會依次檢查；尚未到期的對象按原間隔執行。"); }
        return;
    }

}
@end

@interface DY778RadarPersonController ()
@property(nonatomic, copy) NSString *account;
@property(nonatomic, copy) NSDictionary *person;
@end
@implementation DY778RadarPersonController
- (void)viewDidLoad {
    [super viewDidLoad]; self.account = DY778RadarStore.shared.accountID;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:DY778RadarStoreChanged object:nil];
}
- (void)refresh {
    self.person = [self.account isEqual:DY778RadarStore.shared.accountID] ? [DY778RadarStore.shared target:self.personID] : nil;
    self.title = DY778RadarDisplayName(self.person); [super refresh];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 4; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section == 0 ? 3 : section == 1 ? 4 : 3; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return @[@"個人資料", @"最新可見資料", @"檢測狀態", @"管理"][(NSUInteger)section]; }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) return @"優先顯示插件備註，其次抖音備註，最後暱稱。點擊個人簡介複製原文（保留換行）；空簡介會清空剪貼簿。未返回簡介時保留上次內容，不記為清空。";
    if (section == 1) return @"數值以最近成功讀取為準。開啟提醒後，四項可見數量變化均會提示；— 表示未提供，不按 0 處理。";
    return section == 3 ? @"重建後首次讀取數值、簡介和喜歡只建立基線；移除對象後已有檔案保留。" : nil;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section == 0) {
        if (path.row == 0) return DY778RadarPersonCell(self.person, [NSString stringWithFormat:@"暱稱：%@\n抖音號：%@", DY778RadarString(self.person[@"name"]), DY778RadarString(self.person[@"handle"])], NO);
        if (path.row == 2) {
            NSString *title = @"個人簡介 · 點擊複製";
            NSString *detail = DY778RadarSignatureText(self.person[@"signature"]);
            if (self.person[@"signatureAvailable"] && ![self.person[@"signatureAvailable"] boolValue])
                title = self.person[@"signature"] ? @"上次讀取的簡介 · 本次未返回" : @"個人簡介 · 暫未讀取";
            if ([self.person[@"signatureCheckedAt"] doubleValue] > 0)
                detail = [detail stringByAppendingFormat:@"\n\n讀取於 %@", DY778RadarDateText([self.person[@"signatureCheckedAt"] doubleValue])];
            else if (self.person[@"signature"]) detail = [detail stringByAppendingString:@"\n\n新增時的資料，等待首次檢測"];
            if ([self.person[@"signatureChangedAt"] doubleValue] > 0)
                detail = [detail stringByAppendingFormat:@"\n最近變化 %@", DY778RadarDateText([self.person[@"signatureChangedAt"] doubleValue])];
            return DY778RadarCell(title, detail, @"text.alignleft", NO);
        }
        return DY778RadarCell(@"備註名", DY778RadarString(self.person[@"note"]).length ? self.person[@"note"] : DY778RadarString(self.person[@"remark"]).length ? [@"抖音備註：" stringByAppendingString:self.person[@"remark"]] : @"設定一個好記的名字", @"pencil", YES);
    }
    if (path.section == 1) {
        NSString *key = @[@"received", @"following", @"followers", @"likes"][(NSUInteger)path.row];
        NSString *number = [self.person[@"counts"][key] stringValue] ?: @"—";
        NSString *detail = [NSString stringWithFormat:@"最近可見 %@", number];
        for (NSDictionary *change in self.person[@"lastChanges"]) if ([change[@"key"] isEqual:key]) {
            long long delta = [change[@"delta"] longLongValue];
            detail = [detail stringByAppendingFormat:@"\n最近變化 %@%lld（%@ → %@）", delta > 0 ? @"+" : @"", delta, change[@"before"], change[@"after"]];
            if ([change[@"timestamp"] doubleValue] > 0) detail = [detail stringByAppendingFormat:@"\n%@", DY778RadarDateText([change[@"timestamp"] doubleValue])];
            break;
        }
        return DY778RadarCell(DY778RadarMetricName(key), detail, @[@"hand.thumbsup", @"person.badge.plus", @"person.2", @"heart"][(NSUInteger)path.row], NO);
    }
    if (path.section == 2) {
        if (path.row == 0) return DY778RadarCell(@"資料檢測", [NSString stringWithFormat:@"%@\n%@", DY778RadarDateText([self.person[@"checkedAt"] doubleValue]), self.person[@"status"] ?: @"對象已移除或帳號已切換"], @"clock", NO);
        if (path.row == 1) return DY778RadarCell(@"喜歡列表", [NSString stringWithFormat:@"%@\n%@", self.person[@"likesStatus"] ?: @"等待首次讀取", DY778RadarDateText([self.person[@"likesCheckedAt"] doubleValue])], @"heart", NO);
        return DY778RadarCell(@"此人的動態檔案", @"查看作品、數值和簡介變化", @"clock.arrow.circlepath", YES);
    }
    if (path.row == 0) return DY778RadarCell([self.person[@"paused"] boolValue] ? @"繼續檢測" : @"暫停此人檢測", nil, @"pause.circle", NO);
    if (path.row == 1) return DY778RadarCell(@"重建檢測基線", @"下一輪只儲存初始狀態", @"arrow.triangle.2.circlepath", NO);
    return DY778RadarCell(@"移除關注對象", nil, @"person.crop.circle.badge.minus", NO);
}
- (void)editNote {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"設定備註" message:@"僅用於特別關注，搜尋和提醒也會優先顯示。留空恢復抖音備註或暱稱。" preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle = DY778RadarStyle(); alert.view.tintColor = DY778RadarAccent();
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) { field.text = DY778RadarString(self.person[@"note"]); field.placeholder = DY778RadarDisplayName(self.person); field.clearButtonMode = UITextFieldViewModeWhileEditing; }];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"儲存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        if (![self checkAccount:self.account]) return;
        NSString *note = [weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
        if (note.length > 40) { dispatch_async(dispatch_get_main_queue(), ^{ DY778RadarMessage(self, @"備註太長", @"請使用 40 個字以內的備註。"); }); return; }
        [DY778RadarStore.shared updateTarget:self.personID values:@{@"note": note}]; [DY778RadarStore.shared save]; DY778RadarToast(self, @"備註已儲存");
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES]; if (![self checkAccount:self.account] || !self.person) return;
    if (path.section == 0) {
        if (path.row == 1) [self editNote];
        else if (path.row == 2) DY778RadarCopySignature(self, self.person[@"signature"]);
        else DY778RadarCopy(self, DY778RadarString(self.person[@"handle"]));
        return;
    }
    if (path.section == 2 && path.row == 2) { DY778RadarHistoryController *history = [DY778RadarHistoryController new]; history.personID = self.personID; [self.navigationController pushViewController:history animated:YES]; return; }
    if (path.section != 3) return;
    if (path.row == 0) [DY778RadarStore.shared updateTarget:self.personID values:@{@"paused": @(![self.person[@"paused"] boolValue])}];
    if (path.row == 1) DY778RadarConfirm(self, @"重建基線？", @"下次檢測會作為新的起點，已有檔案不會刪除。", @"重建基線", ^{ if (![self checkAccount:self.account]) return; [DY778RadarMonitor.shared invalidateTarget:self.personID]; [DY778RadarStore.shared resetBaseline:self.personID]; });
    if (path.row == 2) DY778RadarConfirm(self, @"移除此人？", @"停止檢測此人的動態，已儲存的檔案仍可查看。", @"移除", ^{ if (![self checkAccount:self.account]) return; [DY778RadarStore.shared removeTarget:self.personID]; [self.navigationController popViewControllerAnimated:YES]; });
}
@end
