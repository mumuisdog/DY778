// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778LiveTaskTiming.h"
#import "DY778FansCheckin.h"
#import "DY778FansCheckinPolicy.h"
#import "DY778LiveEntryAppearance.h"
#import "DY778LiveEntryAsset.h"
#import "DY778AccountScope.h"
#import "DY778LivePoints.h"
#import "DY778LivePointsPolicy.h"
#import "DY778Storage.h"
#import "DY778DrawReminderPolicy.h"
#import "DY778SettingsSearch.h"
#import "DY778Enhancements.h"
#import "DY778RadarUI.h"
#import "DY778Core.h"
#import "DY778QuickSettings.h"
#import "DY778ToastPreferences.h"
#import "DY778AccountSwitch.h"
#import "DY778CommentColor.h"
#import "DY778CommentVisibility.h"
#import "DY778AudioBoost.h"
#import "DY778TabBarLabels.h"
#import "DY778CommentStyleEditor.h"
#import "DY778AIComment.h"
#import "DY778AICommentToolbar.h"
#import "DY778ButtonAsset.h"
#import "DY778LiveIdentity.h"
#import "DY778LiveAnalysis.h"
#import "DY778LiveAnalysisDisplay.h"
#import "DY778LiveAnalysisSession.h"
#import "DY778Backup.h"
#import "DY778Recall.h"
#import "DY778EditHistory.h"
#import "DY778LuckyBag.h"
#import "DY778MessageUI.h"
#import "DY778Avatar.h"
#import "DY778FansRowCell.h"
#import "DY778Help.h"
#import "DY778RecallNotifications.h"
#import "DY778CacheCleaner.h"
#import "DY778LiveLikePolicy.h"
#import "DY778LiveGuest.h"
#import "DY778LiveTools.h"
#import "DY778LiveGuestBrowser.h"
#import "DY778LiveAppearance.h"
#import "DY778LiveAnalysisAppearance.h"
#import "DY778LiveClockStyle.h"
#import "DY778FansLevelBadge.h"
#import "DY778FansLibraryUI.h"
#import "DY778LiveEntries.h"
#import "DY778ShareParser.h"
#import "DY778SettingsPolicy.h"
#import "DY778DisplayStats.h"
#import "DY778Spark.h"
#import "DY778ListClear.h"
#import "DY778RedEnvelope.h"
#import "DY778SuperLucky.h"
#import "DY778UsageNotice.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>

static UIImage *DY778EntryIcon(void);
static NSString *DY778BuildTimeLabel(void) {
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    formatter.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:8 * 60 * 60];
    BOOL seconds=DY778BuildTime.length==19;
    formatter.dateFormat = seconds ? @"yyyy-MM-dd HH:mm:ss" : @"yyyy-MM-dd HH:mm";
    NSDate *date = [formatter dateFromString:DY778BuildTime];
    if (!date) return DY778BuildTime;
    formatter.dateFormat = seconds ? @"yyyy年M月d日 HH:mm:ss" : @"yyyy年M月d日 HH:mm";
    return [[formatter stringFromDate:date] stringByAppendingString:@"（UTC+8）"];
}

static NSDictionary *DY778Row(NSString *title, NSString *subtitle, NSString *kind, NSString *key, NSString *icon) {
    return @{@"title": title ?: @"", @"subtitle": subtitle ?: @"", @"kind": kind, @"key": key, @"icon": icon ?: @"circle"};
}
static NSDictionary *DY778Options(NSString *title, NSString *key, NSArray *labels, NSArray *values) {
    NSMutableDictionary *row = [DY778Row(title, @"", @"choice", key, @"slider.horizontal.3") mutableCopy];
    row[@"labels"] = labels; row[@"values"] = values; return row;
}
static NSDictionary *DY778Range(NSString *title, NSString *key, double low, double high, NSString *unit) {
    NSMutableDictionary *row = [DY778Row(title, @"", @"slider", key, @"slider.horizontal.3") mutableCopy];
    row[@"min"] = @(low); row[@"max"] = @(high); row[@"unit"] = unit; return row;
}
static NSDictionary *DY778Section(NSString *title, NSString *footer, NSArray *rows) {
    return @{@"title": title, @"footer": footer ?: @"", @"rows": rows};
}
static BOOL DY778TimingNumberKey(NSString *key) {
    return [key hasSuffix:@".entrySeconds"] || [key hasSuffix:@".remainingSeconds"];
}
static NSDictionary *DY778TimingSection(NSString *prefix) {
    BOOL points=[prefix isEqual:@"livePoints"];
    NSString *key=[prefix stringByAppendingString:@".timing"], *mode=DY778String(key);
    NSArray *labels=points ? @[@"立即領取",@"當日結束前領取",@"入場延時領取"] : @[@"立即參與",@"倒數計時參與",@"入場延時參與"];
    NSMutableArray *rows=[NSMutableArray arrayWithObject:DY778Options(@"開始方式",key,labels,@[@"immediate",@"remaining",@"entry"])];
    NSString *note=points ? @"預設入場後立即檢查，只領取官方標為可領的檔位。" : @"預設立即開始自動處理，仍遵循操作等待時間與官方參與條件。";
    if ([mode isEqual:@"remaining"]) {
        note=points ? @"以北京時間每天 00:00 為界。當日剩餘時間不超過設定秒數時開始檢查，請在此期間保持直播間可見。" : @"每場獨立計時，倒數計時不超過設定秒數時開始。沒有可靠倒數計時會繼續等待，請為操作和資格核對預留時間。";
        [rows addObject:DY778Row(points ? @"當日剩餘秒數" : @"活動剩餘秒數",@"1–86400 秒，預設 30 秒",@"number",[prefix stringByAppendingString:@".remainingSeconds"],@"timer")];
    } else if ([mode isEqual:@"entry"]) {
        note=@"入場達到設定時長後開始，同一直播間後續任務無需再等。換房或換帳號重新計時。";
        [rows addObject:DY778Row(@"入場等待秒數",@"1–86400 秒，預設 10 秒",@"number",[prefix stringByAppendingString:@".entrySeconds"],@"clock")];
    }
    return DY778Section(points ? @"自動領取時機" : @"自動參與時機",note,rows);
}
static BOOL DY778StyleRowEnabled(NSDictionary *row) {
    NSString *key=row[@"key"];
    if ([row[@"kind"] isEqual:@"commentSymbol"] || [key isEqual:@"resetCommentSymbols"] || [key isEqual:@"addCommentSymbol"])
        return [DY778String(@"comments.publishColor") isEqual:@"symbols"];
    if ([key isEqual:@"comments.presetType"] || [key isEqual:@"comments.presetPattern"])
        return [DY778String(@"comments.publishColor") isEqual:@"preset"];
    return YES;
}

static NSAttributedString *DY778CommentRenderedSample(NSString *sample) {
    NSString *mode=DY778String(@"comments.publishColor");
    if ([mode isEqual:@"preset"]) return DY778CommentPresetStylePreview(sample,
        (NSInteger)DY778Number(@"comments.presetType"),DY778String(@"comments.presetPattern"));
    return DY778CommentStylePreview(sample,[DY778Preferences() objectForKey:@"comments.colorSymbols"],
        [mode isEqualToString:@"symbols"]);
}

static NSString *DY778CommentPreviewIssue(NSString *sample) {
    if (![DY778String(@"comments.publishColor") isEqual:@"preset"]) return nil;
    NSDictionary *plan=DY778CommentPresetPreview(sample,(NSInteger)DY778Number(@"comments.presetType"),
        DY778String(@"comments.presetPattern"));
    return [plan[@"error"] isKindOfClass:NSString.class] ? plan[@"error"] : nil;
}

@interface DY778SliderCell : UITableViewCell
@property(nonatomic, strong) UILabel *name;
@property(nonatomic, strong) UILabel *valueLabel;
@property(nonatomic, strong) UISlider *slider;
@property(nonatomic, copy) NSString *preferenceKey;
@property(nonatomic, copy) NSString *unit;
@end
@implementation DY778SliderCell
- (instancetype)init {
    if ((self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil])) {
        self.backgroundColor = DY778CardBackground(); self.selectionStyle = UITableViewCellSelectionStyleNone;
        _name = [UILabel new]; _name.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        _name.adjustsFontForContentSizeCategory = YES; _name.numberOfLines = 0; _name.textColor = UIColor.labelColor;
        _valueLabel = [UILabel new]; _valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightMedium];
        _valueLabel.textColor = DY778Accent();
        [_valueLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        UIStackView *top = [[UIStackView alloc] initWithArrangedSubviews:@[_name, _valueLabel]]; top.spacing = 12;
        _slider = [UISlider new]; _slider.minimumTrackTintColor = DY778Accent();
        [_slider addTarget:self action:@selector(changed:) forControlEvents:UIControlEventValueChanged];
        [_slider addTarget:self action:@selector(trackingEnded:) forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel];
        UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[top, _slider]];
        stack.axis = UILayoutConstraintAxisVertical; stack.spacing = 7; stack.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:stack];
        [NSLayoutConstraint activateConstraints:@[
            [stack.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:20],
            [stack.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-20],
            [stack.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:15],
            [stack.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-12],
            [_slider.heightAnchor constraintGreaterThanOrEqualToConstant:44]
        ]];
    }
    return self;
}
- (void)updateValue {
    if ([self.unit isEqualToString:@"%"])
        self.valueLabel.text = [NSString stringWithFormat:@"%.0f%%", self.slider.value * 100];
    else if ([self.unit isEqualToString:@"pt"])
        self.valueLabel.text = [NSString stringWithFormat:@"%.0f pt", self.slider.value];
    else if ([@[@"liveInfo.refresh",@"seatAudience.refresh"] containsObject:self.preferenceKey])
        self.valueLabel.text = [NSString stringWithFormat:@"%.0f 秒", roundf(self.slider.value)];
    else self.valueLabel.text = [NSString stringWithFormat:@"%.1f 秒", self.slider.value];
    self.slider.accessibilityValue = self.valueLabel.text;
}
- (void)changed:(UISlider *)slider {
    float value = [self.unit isEqualToString:@"pt"] ? roundf(slider.value) : roundf(slider.value * 100) / 100;
    if ([self.preferenceKey isEqualToString:@"liveLike.interval"]) value = DY778LiveLikeInterval(slider.value);
    if ([self.preferenceKey isEqualToString:@"liveLike.pause"]) value = DY778LiveLikePause(slider.value);
    if ([self.preferenceKey isEqual:@"liveInfo.refresh"] || [self.preferenceKey isEqual:@"seatAudience.refresh"]) value = roundf(slider.value);
    if (!slider.tracking) slider.value = value;
    [self updateValue];
    if (fabs(DY778Number(self.preferenceKey)-value)>.00001) DY778Set(self.preferenceKey, @(value));
}
- (void)trackingEnded:(UISlider *)slider {
    [self changed:slider];
    slider.value=DY778Number(self.preferenceKey); [self updateValue];
}
@end

@interface DY778CommentSampleEditor : UIViewController
@property(nonatomic,copy) NSString *initialSample;
@property(nonatomic,strong) UITextField *input;
@property(nonatomic,strong) UILabel *result;
@property(nonatomic,strong) UILabel *issue;
@end

@implementation DY778CommentSampleEditor
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"編輯範例";
    self.view.backgroundColor=DY778Background();
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"儲存" style:UIBarButtonItemStyleDone target:self action:@selector(saveSample)];
    self.input=[UITextField new];
    self.input.text=self.initialSample;
    self.input.accessibilityLabel=@"範例文字";
    self.input.placeholder=@"留空恢復預設範例";
    self.input.borderStyle=UITextBorderStyleRoundedRect;
    self.input.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    self.input.adjustsFontForContentSizeCategory=YES;
    self.input.smartQuotesType=UITextSmartQuotesTypeNo;
    self.input.smartDashesType=UITextSmartDashesTypeNo;
    self.input.autocorrectionType=UITextAutocorrectionTypeNo;
    [self.input addTarget:self action:@selector(updateSample) forControlEvents:UIControlEventEditingChanged];
    UILabel *heading=[UILabel new];
    heading.text=@"傳送預覽"; heading.textColor=UIColor.secondaryLabelColor;
    heading.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.result=[UILabel new]; self.result.numberOfLines=0;
    self.result.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    self.result.adjustsFontForContentSizeCategory=YES;
    self.issue=[UILabel new]; self.issue.numberOfLines=0;
    self.issue.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.issue.adjustsFontForContentSizeCategory=YES; self.issue.textColor=UIColor.secondaryLabelColor;
    UIStackView *card=[[UIStackView alloc] initWithArrangedSubviews:@[self.input,heading,self.result,self.issue]];
    card.axis=UILayoutConstraintAxisVertical; card.spacing=12; card.layoutMarginsRelativeArrangement=YES;
    card.directionalLayoutMargins=NSDirectionalEdgeInsetsMake(16,16,16,16);
    card.backgroundColor=DY778CardBackground(); card.layer.cornerRadius=16;
    card.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:card];
    UILayoutGuide *area=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[[card.leadingAnchor constraintEqualToAnchor:area.leadingAnchor constant:16],
        [card.trailingAnchor constraintEqualToAnchor:area.trailingAnchor constant:-16],
        [card.topAnchor constraintEqualToAnchor:area.topAnchor constant:16],
        [self.input.heightAnchor constraintGreaterThanOrEqualToConstant:44]]];
    [self updateSample];
}
- (void)updateSample {
    self.result.attributedText=DY778CommentRenderedSample(self.input.text ?: @"");
    self.issue.text=DY778CommentPreviewIssue(self.input.text ?: @"");
    self.issue.hidden=!self.issue.text.length;
}
- (void)saveSample {
    DY778Set(@"comments.colorSample",self.input.text ?: @"");
    if (self.navigationController.viewControllers.count>1) [self.navigationController popViewControllerAnimated:YES];
    else [self dismissViewControllerAnimated:YES completion:nil];
}
@end

@interface DY778SettingsViewController : UITableViewController <UIColorPickerViewControllerDelegate, UISearchBarDelegate>
@property(nonatomic, copy) NSString *page;
@property(nonatomic,strong) UISearchBar *featureSearch;
@property(nonatomic) BOOL giftRefreshQueued;
@property(nonatomic,copy) NSString *featureQuery;
@property(nonatomic,strong) NSArray *featureIndex;
@property(nonatomic,strong) NSMutableDictionary *searchControllers;
@property(nonatomic) BOOL indexing;
@property(nonatomic, strong) NSArray *sections;
@property(nonatomic, copy) NSString *colorKey;
@property(nonatomic, strong) UIStackView *headerStack;
@property(nonatomic, strong) UIView *preview;
@property(nonatomic, strong) UIImageView *aboutAvatar;
@property(nonatomic, weak) UIAlertController *formatAlert;
@property(nonatomic, weak) UIAlertController *numberAlert;
@property(nonatomic, copy) NSString *numberKey;
@property(nonatomic, weak) UIAlertController *rateAlert;
@property(nonatomic, copy) NSString *rateKey;
@property(nonatomic) BOOL cacheStatisticsPending;
@property(nonatomic, strong) NSDictionary *cacheStatistics;
@property(nonatomic) BOOL needsRefresh;
@property(nonatomic) BOOL resizingHeader;
@property(nonatomic) CGFloat quickContentHeight, measuredHeaderWidth;
@property(nonatomic,copy) UIContentSizeCategory measuredHeaderCategory;
@property(nonatomic) BOOL usageNoticeVisible;
@property(nonatomic) BOOL leavingForNotice;
@property(nonatomic, copy) NSString *fansCheckinAccount;
@property(nonatomic) NSUInteger fansCheckinGeneration;
@property(nonatomic, strong) NSDictionary *fansCheckinSnapshot;
@property(nonatomic) BOOL fansRosterLoading, fansRosterAutoRequested, fansRosterTransition;
@property(nonatomic) NSUInteger fansRosterRequest;
@property(nonatomic, copy) NSString *fansRosterMessage;
@property(nonatomic) NSUInteger entryIconSelection;
@property(nonatomic) BOOL entryIconLoading;
@property(nonatomic,copy) NSArray<NSString *> *relayModels;
@property(nonatomic,copy) NSString *relayStatus;
@property(nonatomic,strong) NSURL *relayEndpoint;
@property(nonatomic) BOOL relayLoading;
@property(nonatomic) NSUInteger relayRequest;
@end
@implementation DY778SettingsViewController
- (instancetype)initWithPage:(NSString *)page {
    if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) self.page = page;
    return self;
}
- (NSDictionary *)liveEntryAppearanceItem {
    NSString *prefix=@"liveEntries.appearance.";
    if (![self.page hasPrefix:prefix]) return nil;
    NSString *identifier=[self.page substringFromIndex:prefix.length];
    for (NSDictionary *item in DY778LiveEntryAppearanceItems())
        if ([item[@"key"] isEqual:identifier]) return item;
    return nil;
}
- (void)pickLiveEntryIcon:(NSString *)identifier {
    [self pickLiveEntryIcon:identifier fromFiles:NO];
}
- (void)pickLiveEntryIcon:(NSString *)identifier fromFiles:(BOOL)fromFiles {
    if (self.entryIconLoading) return;
    NSUInteger selection=++self.entryIconSelection;
    __weak typeof(self) weakSelf=self;
    self.entryIconLoading=DY778PickLiveEntryIcon(self,fromFiles,^(NSString *icon,NSString *message) {
        DY778SettingsViewController *page=weakSelf;
        if (!page || page.entryIconSelection!=selection) { DY778DiscardLiveEntryAsset(icon); return; }
        page.entryIconLoading=NO;
        if (icon) {
            NSString *key=DY778LiveEntryIconKey(identifier), *old=DY778String(key);
            DY778Set(DY778LiveEntryTransparentKey(identifier),@YES);
            DY778Set(DY778LiveEntryHideTextKey(identifier),@YES);
            DY778Set(key,icon);
            DY778DiscardLiveEntryAsset(old);
        }
        else if (message) DY778Toast(message);
        if (![page isCurrentPage]) { page.needsRefresh=YES; return; }
        [page refresh];
    });
    if (self.entryIconLoading) self.needsRefresh=YES;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.cacheStatistics = DY778CachedCacheStatistics();
    self.tableView.rowHeight = UITableViewAutomaticDimension; self.tableView.estimatedRowHeight = 72;
    self.tableView.sectionHeaderHeight = UITableViewAutomaticDimension;
    self.tableView.sectionFooterHeight = UITableViewAutomaticDimension;
    self.tableView.showsVerticalScrollIndicator = NO;
    self.tableView.opaque = YES; self.tableView.clipsToBounds = YES;
    self.tableView.separatorInset = UIEdgeInsetsMake(0, 20, 0, 20);
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.tableView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentAutomatic;
    if (@available(iOS 15.0, *)) self.tableView.sectionHeaderTopPadding = 6;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(preferencesChanged:) name:DY778PreferencesChangedNotification object:nil];
    if ([self.page isEqual:@"aiComment"] || [self.page isEqual:@"aiComment.models"])
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(relayConfigurationChanged:) name:DY778PreferencesChangedNotification object:nil];
    if ([self.page isEqual:@"fansCheckin"]) {
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(fansCheckinChanged:) name:DY778FansCheckinChanged object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(fansCheckinChanged:) name:DY778AccountScopeChangedNotification object:nil];
    }
    if ([self.page isEqual:@"livePoints"])
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(environmentChanged:) name:@"DY778LivePointsChanged" object:nil];
    if ([self.page isEqual:@"commentVisibility"])
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(commentVisibilityStatusChanged:) name:DY778CommentVisibilityStatusChangedNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(environmentChanged:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(environmentChanged:) name:UIContentSizeCategoryDidChangeNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(archiveChanged:) name:DY778RecallChangedNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(cacheStatisticsChanged:) name:DY778CacheStatisticsChangedNotification object:nil];
    if ([self.page isEqualToString:@"home"]) {
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(environmentChanged:) name:DY778RadarStoreChanged object:nil];
    }
    if ([self.page isEqualToString:@"cache"]) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refreshCacheUsage)];
        self.navigationItem.rightBarButtonItem.accessibilityLabel = @"重新統計快取";
        self.refreshControl = [UIRefreshControl new]; self.refreshControl.tintColor = DY778Accent();
        [self.refreshControl addTarget:self action:@selector(refreshCacheUsage) forControlEvents:UIControlEventValueChanged];
    }
    [self refresh];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (DY778QuickOwnsController(self.navigationController)) [self.navigationController.parentViewController.view setNeedsLayout];
    [self loadRelayDataIfNeeded];
    if ([self.page isEqual:@"fansCheckin"] && !self.fansRosterAutoRequested) {
        if ([self fansCheckinScopeCurrent]) [self refreshFansCheckinRosterQuietly:YES];
    }
    [self presentRequiredUsageNotice];
    if (self.aboutAvatar) DY778LoadCurrentAccountAvatar(self.aboutAvatar);
    if ([self.page isEqualToString:@"cache"] || [self.page isEqualToString:@"home"]) [self loadCacheUsage:NO];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (self.needsRefresh) [self refresh];
    if ([self.page isEqualToString:@"home"]) self.tableView.userInteractionEnabled = DY778UsageNoticeAccepted();
}
- (void)presentRequiredUsageNotice {
    if (![self.page isEqualToString:@"home"] || DY778UsageNoticeAccepted() || self.usageNoticeVisible || self.leavingForNotice || ![self isCurrentPage]) return;
    self.tableView.userInteractionEnabled = NO;
    self.usageNoticeVisible = YES;
    __weak typeof(self) weakSelf = self;
    BOOL presented = DY778PresentUsageNotice(self, ^(BOOL accepted) {
        DY778SettingsViewController *self = weakSelf;
        if (!self) return;
        self.usageNoticeVisible = NO;
        self.tableView.userInteractionEnabled = accepted;
        if (!accepted) {
            self.leavingForNotice = YES;
            UINavigationController *navigation = self.navigationController;
            if (navigation.viewControllers.firstObject == self && DY778CloseQuickCard(navigation)) return;
            if (navigation.viewControllers.firstObject == self && navigation.presentingViewController)
                [navigation dismissViewControllerAnimated:YES completion:nil];
            else if (navigation.topViewController == self && navigation.viewControllers.count > 1)
                [navigation popViewControllerAnimated:YES];
            else [self dismissViewControllerAnimated:YES completion:nil];
        }
    });
    if (!presented) self.usageNoticeVisible = NO;
}

- (void)dealloc { [NSNotificationCenter.defaultCenter removeObserver:self]; }
- (UIStatusBarStyle)preferredStatusBarStyle { return DY778InterfaceStyle() == UIUserInterfaceStyleDark ? UIStatusBarStyleLightContent : UIStatusBarStyleDarkContent; }
- (BOOL)isCurrentPage { return self.isViewLoaded && self.view.window && self.navigationController.topViewController == self; }
- (void)environmentChanged:(NSNotification *)notification {
    [self presentRequiredUsageNotice];
    self.needsRefresh = YES;
    if ([self isCurrentPage]) { [self refresh]; if ([self.page isEqualToString:@"cache"] || [self.page isEqualToString:@"home"]) [self loadCacheUsage:NO]; }
}
- (void)archiveChanged:(NSNotification *)notification {
    if (![self.page isEqualToString:@"recall"]) return;
    if (![self isCurrentPage]) { self.needsRefresh = YES; return; }
    for (NSIndexPath *path in self.tableView.indexPathsForVisibleRows) {
        if (![[self rowAt:path][@"key"] isEqualToString:@"archive"]) continue;
        [self.tableView cellForRowAtIndexPath:path].detailTextLabel.text = [NSString stringWithFormat:@"%lu 條已撤回記錄 · 點擊查看", (unsigned long)DY778RecallCount()];
    }
}
- (void)commentVisibilityStatusChanged:(__unused NSNotification *)notification {
    if (![self.page isEqual:@"commentVisibility"]) return;
    if (![self isCurrentPage]) { self.needsRefresh=YES;return; }
    [self refresh];
}
- (BOOL)updateSliderForPreference:(NSString *)key {

    for (NSDictionary *section in self.sections) for (NSDictionary *row in section[@"rows"]) {
        if (![row[@"kind"] isEqual:@"slider"] || ![row[@"key"] isEqual:key]) continue;
        for (UITableViewCell *visible in self.tableView.visibleCells) {
            if (![visible isKindOfClass:DY778SliderCell.class]) continue;
            DY778SliderCell *cell=(DY778SliderCell *)visible;
            if (![cell.preferenceKey isEqual:key] || cell.slider.tracking) continue;
            cell.slider.value=DY778Number(key); [cell updateValue];
        }
        return YES;
    }
    return NO;
}
- (BOOL)updateSimpleSwitchForPreference:(NSString *)key {
    if (!([key hasPrefix:@"toast."] || [key hasPrefix:@"quickSettings."] || [key hasPrefix:@"liveAnalysis.display."])) return NO;
    for (NSIndexPath *path in self.tableView.indexPathsForVisibleRows) {
        if (path.section < 0 || (NSUInteger)path.section >= self.sections.count) continue;
        NSArray *rows = self.sections[path.section][@"rows"];
        if (path.row < 0 || (NSUInteger)path.row >= rows.count || ![rows[path.row][@"key"] isEqual:key]) continue;
        UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:path];
        if (![cell.accessoryView isKindOfClass:UISwitch.class]) continue;
        id value = [DY778Preferences() objectForKey:key];
        [(UISwitch *)cell.accessoryView setOn:![value isKindOfClass:NSNumber.class] || [value boolValue] animated:NO];
    }
    return YES;
}
- (void)preferencesChanged:(NSNotification *)notification {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(), ^{ [self preferencesChanged:notification]; }); return; }
    NSString *key = notification.userInfo[@"key"];
    BOOL theme = !key.length || [key isEqualToString:@"appearance"] || [key isEqualToString:@"accent"];
    BOOL preview = [key hasPrefix:@"time."] || [key hasPrefix:@"edit."] || [@[@"recall.enabled", @"recall.badge", @"recall.badgeText", @"recall.position", @"recall.tintBubble", @"recall.plainBubbleOnSkin", @"recall.bubbleColor"] containsObject:key];
    BOOL relevant = theme || [self.page isEqualToString:@"home"] || [self.page isEqualToString:@"about"] ||
        ([self.page isEqual:@"aiComment.models"] && [key hasPrefix:@"aiComment."]) ||
        ([self.page isEqual:@"aiComment.toolbar"] && [key hasPrefix:@"aiComment.toolbar"]) ||
        ([self.page isEqualToString:@"livePoints"] && [key isEqual:@"livePoints.enabled"]) ||
        ([self.page isEqualToString:@"liveIdentity"] && [key hasPrefix:@"liveTools."]) ||
        ([self.page hasPrefix:@"liveEntries.appearance"] &&
            ([key hasPrefix:@"liveEntries.icon."] || [key hasPrefix:@"liveEntries.transparent."] || [key hasPrefix:@"liveEntries.hideText."])) ||
        ([@[@"autoPlay",@"playback"] containsObject:self.page] && [@[@"autoPlay.enabled",@"playback.stopAtEnd"] containsObject:key]) ||
        ([key isEqualToString:@"liveEntries.snapToEdge"] && [@[@"liveIdentity", @"liveTools", @"liveAnalysis" , @"redEnvelope", @"lucky", @"superLucky"] containsObject:self.page]) ||
        ([self.page isEqualToString:@"profilePrivacy"] && ([key hasPrefix:@"profile."] || [key hasPrefix:@"privacy."])) ||
        ([self.page isEqualToString:@"accountSwitch"] && [key hasPrefix:@"account."]) ||
        ([self.page isEqualToString:@"quickSettings.preferences"] && [key hasPrefix:@"quickSettings."]) ||
        ([self.page isEqualToString:@"toast.preferences"] && [key hasPrefix:@"toast."]) ||
        ([self.page isEqualToString:@"liveAnalysisDisplay"] && [key hasPrefix:@"liveAnalysis.display."]) ||
        ([self.page isEqualToString:@"commentVisibility"] && [key isEqualToString:@"comments.visibilityEnabled"]) ||
        ([self.page isEqualToString:@"playback"] && ([key hasPrefix:@"caption."] || [key hasPrefix:@"tabLabels."] || [key hasPrefix:@"feed.lowLikes."])) ||
        ([self.page isEqualToString:@"newGroupMute"] && [key hasPrefix:@"messages."]) ||
        ([self.page isEqualToString:@"shareParser"] && [key hasPrefix:@"share."]) ||
        [key hasPrefix:[self.page stringByAppendingString:@"."]];
    if (!relevant) return;
    if (![self isCurrentPage]) { self.needsRefresh = YES; return; }
    if ([self updateSliderForPreference:key]) {
        if (preview) [UIView performWithoutAnimation:^{ [self updatePreview]; }];
        return;
    }
    if ([self updateSimpleSwitchForPreference:key]) return;
    if ([key isEqualToString:@"time.fontSize"] || [key isEqualToString:@"time.opacity"] ||
        [key isEqualToString:@"time.color"] || [key isEqualToString:@"recall.bubbleColor"] || [key isEqualToString:@"edit.bubbleColor"]) {
        [UIView performWithoutAnimation:^{ [self updatePreview]; }]; return;
    }
    if ([key isEqualToString:@"lucky.delay"] || [key isEqualToString:@"redEnvelope.delay"] || [key isEqualToString:@"superLucky.delay"] || [key isEqualToString:@"liveLike.interval"] || [key isEqualToString:@"liveLike.pause"] ||
        [@[@"seatAudience.refresh", @"liveInfo.refresh", @"liveInfo.fontSize", @"liveInfo.opacity", @"liveEntries.opacity", @"liveTools.identityOpacity", @"liveTools.schedulerOpacity", @"liveAnalysis.entryOpacity", @"redEnvelope.entryOpacity", @"lucky.entryOpacity", @"superLucky.entryOpacity"] containsObject:key]) return;
    [self refresh];
    if (preview && !theme) [UIView performWithoutAnimation:^{ [self updatePreview]; }];
}
- (void)refresh {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(), ^{ [self refresh]; }); return; }
    if (self.fansRosterTransition) { self.needsRefresh=YES; return; }
    CGPoint offset = self.tableView.contentOffset;
    BOOL first = self.sections == nil;
    self.needsRefresh = NO;
    [UIView performWithoutAnimation:^{
        DY778StyleController(self); self.tableView.backgroundColor = DY778Background(); self.tableView.separatorColor = UIColor.separatorColor;
        [self buildSections];
        if (!self.tableView.tableHeaderView) [self buildHeader];
        [self updatePreview];
        [self.tableView reloadData];
        if (!first) [self.tableView setContentOffset:offset animated:NO];
    }];
}
- (BOOL)fansCheckinScopeCurrent {
    return self.fansCheckinAccount.length && DY778AccountScopeMatches(self.fansCheckinAccount, self.fansCheckinGeneration);
}
- (void)fansCheckinChanged:(__unused NSNotification *)notification {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(), ^{ [self fansCheckinChanged:nil]; }); return; }
    if (!self.isViewLoaded || self.indexing) return;
    if (![self fansCheckinScopeCurrent]) { self.fansRosterRequest++; self.fansRosterLoading = NO; }
    [self refresh];
    if (self.viewIfLoaded.window && !self.fansRosterAutoRequested && [self fansCheckinScopeCurrent]) [self refreshFansCheckinRosterQuietly:YES];
}
- (void)refreshFansCheckinRosterQuietly:(BOOL)quiet {
    if (self.fansRosterLoading) return;
    if (![self fansCheckinScopeCurrent]) { [self saveFansCheckinSelected:nil minutes:nil enabled:nil]; return; }
    self.fansRosterAutoRequested = YES; self.fansRosterLoading = YES;
    self.fansRosterMessage = @"正在讀取目前帳號已有粉絲團名單…";
    NSUInteger request = ++self.fansRosterRequest, generation = self.fansCheckinGeneration;
    NSString *account = self.fansCheckinAccount;
    [self refresh];
    __weak typeof(self) weakSelf = self;
    DY778FansCheckinRefreshRoster(account, generation, ^(BOOL complete, NSString *message) {
        DY778SettingsViewController *page = weakSelf;
        if (!page || page.fansRosterRequest != request) return;
        page.fansRosterLoading = NO;
        if (![page.fansCheckinAccount isEqual:account] || page.fansCheckinGeneration != generation || !DY778AccountScopeMatches(account, generation)) {
            page.fansRosterMessage = @"帳號已變化，請重新進入設定。"; [page refresh]; return;
        }
        page.fansRosterMessage = message.length ? message : (complete ? @"已有名單已更新" : @"本次名單未完整取得，已保留已有名單與選擇，可稍後重試。");
        [page refresh];
        if (!quiet) DY778ShowToast(@"fansCheckin", page.fansRosterMessage, NO, NO);
    });
}
- (BOOL)saveFansCheckinSelected:(NSArray *)selected minutes:(NSNumber *)minutes enabled:(NSNumber *)enabled {
    if (![self fansCheckinScopeCurrent]) {
        DY778ShowToast(@"fansCheckin", @"帳號已變化，請重新進入簽到設定", NO, NO);
        [self refresh]; return NO;
    }

    NSDictionary *latest = DY778FansCheckinSnapshot();
    BOOL saved = DY778FansCheckinSave(self.fansCheckinAccount, self.fansCheckinGeneration,
        selected ?: latest[@"selected"] ?: @[],
        minutes ? minutes.integerValue : [latest[@"minutes"] integerValue],
        enabled ? enabled.boolValue : [latest[@"enabled"] boolValue]);
    if (!saved) DY778ShowToast(@"fansCheckin", @"計劃未儲存，請檢查目前帳號後重試", NO, NO);
    [self refresh]; return saved;
}
- (void)editFansCheckinTime {
    if (![self fansCheckinScopeCurrent]) { [self saveFansCheckinSelected:nil minutes:nil enabled:nil]; return; }
    NSInteger minutes = [DY778FansCheckinSnapshot()[@"minutes"] integerValue];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"每日簽到時間" message:@"請輸入手機本地時間，24小時制，例如 08:30。" preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = [NSString stringWithFormat:@"%02ld:%02ld", (long)(minutes / 60), (long)(minutes % 60)];
        field.placeholder = @"HH:mm"; field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
        field.accessibilityLabel = @"每日簽到時間，24小時制";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"儲存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSString *text = [weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSPredicate *valid = [NSPredicate predicateWithFormat:@"SELF MATCHES %@", @"([01][0-9]|2[0-3]):[0-5][0-9]"];
        if (!text || ![valid evaluateWithObject:text]) {
            DY778ShowToast(@"fansCheckin", @"請輸入 00:00–23:59，原計劃已保留", NO, YES); return;
        }
        NSArray *parts = [text componentsSeparatedByString:@":"];
        if ([weakSelf saveFansCheckinSelected:nil minutes:@([parts[0] integerValue] * 60 + [parts[1] integerValue]) enabled:nil])
            DY778ShowToast(@"fansCheckin", @"每日簽到時間已儲存", NO, YES);
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)loadRelayDataIfNeeded {
    BOOL models=[self.page isEqual:@"aiComment.models"];
    if ((!models && ![self.page isEqual:@"aiComment"]) || self.relayLoading || self.relayStatus || self.indexing) return;
    NSURL *endpoint=DY778AIEndpoint(DY778String(@"aiComment.base"));
    if (endpoint && (models || DY778AIKey(endpoint).length)) [self requestRelayData];
}
- (void)relayConfigurationChanged:(NSNotification *)notification {
    if (!NSThread.isMainThread) {
        [self performSelectorOnMainThread:@selector(relayConfigurationChanged:) withObject:notification waitUntilDone:NO];
        return;
    }
    NSString *setting=notification.userInfo[@"key"];
    if (setting.length && ![setting isEqual:@"aiComment.base"] && ![setting isEqual:@"aiComment.key"]) return;
    self.relayRequest++;
    self.relayLoading=NO;
    self.relayModels=nil;
    self.relayStatus=nil;
    self.relayEndpoint=nil;
    if ([self isCurrentPage]) {
        [self loadRelayDataIfNeeded];
        if (!self.relayLoading) [self refresh];
    } else self.needsRefresh=YES;
}
- (void)requestRelayData {
    BOOL models=[self.page isEqual:@"aiComment.models"];
    if ((!models && ![self.page isEqual:@"aiComment"]) || self.relayLoading) return;
    NSURL *endpoint=DY778AIEndpoint(DY778String(@"aiComment.base"));
    if (!endpoint) {
        self.relayStatus=@"請先填寫有效的 HTTPS 服務地址";
        [self refresh];
        return;
    }
    NSString *credential=DY778AIKey(endpoint) ?: @"";
    NSUInteger request=++self.relayRequest;
    self.relayEndpoint=endpoint;
    self.relayLoading=YES;
    [self refresh];
    __weak typeof(self) weakSelf=self;
    void (^finish)(NSArray<NSString *> *,NSString *)=^(NSArray<NSString *> *items,NSString *status) {
        typeof(self) page=weakSelf;
        if (!page || page.relayRequest!=request) return;
        page.relayLoading=NO;
        if (![endpoint isEqual:DY778AIEndpoint(DY778String(@"aiComment.base"))] ||
            ![credential isEqual:(DY778AIKey(endpoint) ?: @"")]) return;
        if (items) page.relayModels=items;
        page.relayStatus=status;
        if ([page isCurrentPage]) [page refresh]; else page.needsRefresh=YES;
    };
    if (models) {
        DY778AIFetchModels(endpoint,credential,^(NSArray<NSString *> *items,NSString *error){
            NSString *status=error ?: [NSString stringWithFormat:@"服務返回 %lu 個模型",(unsigned long)items.count];
            finish(items ?: @[],status);
        });
    } else {
        DY778AIFetchBalance(endpoint,credential,^(NSString *balance,NSString *error){
            finish(nil,balance ?: error ?: @"服務未返回餘額");
        });
    }
}
- (NSArray *)modelPickerSections {
    NSString *current=DY778String(@"aiComment.model");
    NSMutableArray *matches=[NSMutableArray new];
    for (NSString *model in self.relayModels) {
        if (self.featureQuery.length && [model rangeOfString:self.featureQuery options:NSCaseInsensitiveSearch].location==NSNotFound) continue;
        [matches addObject:DY778Row(model,@"",@"relayModel",@"relayModelChoice",@"cpu")];
    }
    NSString *status=self.relayLoading ? @"正在取得模型列表…" : (self.relayStatus ?: @"從目前服務讀取可用模型");
    NSString *footer=@"";
    if (self.relayModels.count && !matches.count && self.featureQuery.length) footer=@"沒有匹配的模型，可修改搜尋詞或手動填寫模型 ID。";
    return @[
        DY778Section(@"目前服務",@"",@[
            DY778Row(@"重新整理模型列表",status,@"action",@"aiComment.refreshModels",@"arrow.clockwise"),
            DY778Row(@"手動填寫模型 ID",current.length ? current : @"點此輸入",@"action",@"aiComment.model",@"pencil")]),
        DY778Section(@"可用模型",footer,matches)];
}
- (NSArray *)commentToolbarSections {
    NSArray *hidden=DY778CommentToolbarHidden();
    NSMutableArray *visibleRows=[NSMutableArray new], *hiddenRows=[NSMutableArray new];
    NSDictionary *icons=@{@"ai":@"text.bubble", @"image":@"photo", @"mention":@"at", @"emoji":@"face.smiling",
        @"voice":@"mic", @"nativeAI":@"wand.and.stars", @"send":@"paperplane", @"hashtag":@"number", @"poi":@"mappin.and.ellipse",
        @"more":@"ellipsis.circle", @"group":@"person.2", @"videoReply":@"video", @"preview":@"eye", @"interact":@"bubble.left.and.bubble.right"};
    for (NSString *item in DY778CommentToolbarOrder()) {
        NSMutableArray *rows=[hidden containsObject:item] ? hiddenRows : visibleRows;
        [rows addObject:DY778Row(DY778CommentToolbarTitle(item),@"",@"toolbarItem",item,icons[item] ?: @"circle")];
    }
    return @[
        DY778Section(@"顯示的按鈕",@"拖動右側手柄調整順序，點減號移除。各按鈕在對應的輸入狀態下顯示。",visibleRows),
        DY778Section(@"已移除",@"點加號可將按鈕放回工具列。",hiddenRows),
        DY778Section(@"",@"",@[DY778Row(@"恢復預設排列",@"",@"action",@"aiComment.toolbarReset",@"arrow.uturn.backward")])];
}
- (void)buildSections {
    if ([self.page isEqualToString:@"home"]) {
        self.title = @"DY778";
        self.sections = @[
            DY778Section(@"訊息", @"", @[
                DY778Row(@"訊息留存", @"防撤回、會話記錄與作品預覽", @"nav", @"recall", @"tray.full.fill"),
                DY778Row(@"編輯歷史", @"訊息原文、編輯版本與提醒", @"nav", @"edit", @"pencil.circle"),
                DY778Row(@"特別關注", @"聯絡人變化與動態檔案", @"nav", @"radar", @"person.crop.circle.badge.checkmark"),
                DY778Row(@"聊天火花", @"本機火花狀態與天數", @"nav", @"spark", @"flame"),
                DY778Row(@"時間標籤", @"僅聊天訊息，格式、位置與顏色", @"nav", @"time", @"clock.fill"),
                DY778Row(@"群訊息提醒", @"新群免打擾、摺疊群特殊通知", @"nav", @"newGroupMute", @"bell.slash")]),
            DY778Section(@"直播", @"", @[
                DY778Row(@"直播資訊", @"線上人數、開播時長與樣式", @"nav", @"liveInfo", @"person.2.wave.2"),
                DY778Row(@"直播資料", @"人氣榜、觀眾送禮值與個人貢獻", @"nav", @"liveAnalysis", @"chart.bar.xaxis"),
                DY778Row(@"直播身份", @"遊客身份與 ttwid 設定", @"nav", @"liveIdentity", @"person.crop.circle.badge.moon"),
                DY778Row(@"懸浮入口", @"統一收納、貼邊與透明度", @"nav", @"liveEntries", @"square.grid.2x2.fill"),
                DY778Row(@"自動點讚", @"直播間雙擊啟動與次數設定", @"nav", @"liveLike", @"hand.thumbsup.fill"),
                DY778Row(@"燈牌助手", @"已點亮燈牌 · 1 鑽續燈", @"nav", @"lamp", @"star.circle.fill"),
                DY778Row(@"紅包助手", @"自動搶紅包、提醒與參與記錄", @"nav", @"redEnvelope", @"dy778.redEnvelope"),
                DY778Row(@"福袋助手", @"參與條件、提醒與福袋記錄", @"nav", @"lucky", @"gift.fill"),
                DY778Row(@"PK進度條", @"兩端精確分與交界差值", @"nav", @"livePK", @"chart.bar.fill"),
                DY778Row(@"連線主播人數", @"PK 與多人連線中每位主播的房間線上人數", @"nav", @"seatAudience", @"person.2.fill"),
                DY778Row(@"超級福袋助手", @"自動參與、提醒與參與記錄", @"nav", @"superLucky", @"gift.circle.fill"),
                DY778Row(@"直播定時彈幕", @"預選內容、傳送間隔與定時任務", @"nav", @"liveTools", @"clock.badge.checkmark"),
                DY778Row(@"粉絲團自動簽到", @"主播多選 · 每日時間 · 免費簽到", @"nav", @"fansCheckin", @"calendar.badge.checkmark"),
                DY778Row(@"直播自動領積分", @"前景靜默領取 · 跨日重置 · 完成提示", @"nav", @"livePoints", @"star.circle")]),
            DY778Section(@"影片與互動", @"", @[
                DY778Row(@"作品解析", @"分享按鈕排序、作品下載與彈窗外觀", @"nav", @"shareParser", @"sparkles"),
                DY778Row(@"影片播放", @"倍速、全螢幕與廣告章節跳過", @"nav", @"playback", @"play.rectangle.fill"),
                DY778Row(@"拍攝增強", @"普通影片拍攝上限 99999 秒", @"nav", @"recording", @"video.badge.plus"),
                DY778Row(@"自動播放", @"獨立設定作品連播與直播卡片停留時間", @"nav", @"autoPlay", @"forward.end"),
                DY778Row(@"評論設定", @"評論排序、正文展開與藍字", @"nav", @"comments", @"text.bubble"),
                DY778Row(@"操作確認", @"作品與評論互動防誤觸", @"nav", @"confirm", @"hand.tap"),
                DY778Row(@"星牌查詢", @"消費等級與粉絲燈牌", @"nav", @"fans", @"star.circle"),
                DY778Row(@"測試功能", @"疑似廣告過濾", @"nav", @"experimental", @"flask"),
                DY778Row(@"主頁與隱私", @"預設作品頁與記錄上傳設定", @"nav", @"profilePrivacy", @"person.crop.circle"),
                DY778Row(@"播放介面比例", @"右側欄、暱稱與文案大小", @"nav", @"playbackScale", @"arrow.up.left.and.arrow.down.right")]),
            DY778Section(@"工具與外觀", @"設定即時生效", @[
                DY778Row(@"帳號切換", @"長按底欄「我」切換或登入帳號", @"nav", @"accountSwitch", @"person.crop.circle"),
                DY778Row(@"列表清理", @"作品與關注清理，支援分類篩選", @"nav", @"listClear", @"rectangle.stack.badge.minus"),
                DY778Row(@"快取管理", @"空間佔用、清理與自動整理", @"nav", @"cache", @"internaldrive.fill"),
                DY778Row(@"外觀設定", @"主題與點綴色", @"nav", @"appearance", @"paintpalette.fill"),
                DY778Row(@"關於插件", @"版本、使用說明與偏好管理", @"nav", @"about", @"info.circle"),
                DY778Row(@"數字自訂", @"主頁與作品數字，僅本機顯示", @"nav", @"displayStats", @"number.circle"),
                DY778Row(@"快捷設定小窗", @"長按底欄我 · 三指雙擊 · 即時修改設定", @"nav", @"quickSettings.preferences", @"rectangle.inset.filled"),
                DY778Row(@"Toast 提示中心", @"總開關與各功能提示，預設全部開啟", @"nav", @"toast.preferences", @"text.bubble")]),
            DY778Section(@"備份與還原", DY778BackupStatus(), @[
                DY778Row(@"一鍵備份", @"完整配置、特別關心及本地記錄 · 匯出 ZIP", @"action", @"backup.export", @"square.and.arrow.up"),
                DY778Row(@"一鍵還原", @"選擇 DY778 備份 · 校驗後下次啟動應用", @"action", @"backup.import", @"square.and.arrow.down"),
                DY778Row(@"一鍵清空", @"二次確認 · 不重置非互關次數限制", @"danger", @"backup.clear", @"trash")])
        ];
    } else if ([self.page isEqualToString:@"fansCheckin"]) {
        self.title = @"粉絲團自動簽到";
        self.fansCheckinSnapshot = DY778FansCheckinSnapshot();
        if (!self.fansCheckinAccount.length) {
            self.fansCheckinAccount = self.fansCheckinSnapshot[@"account"] ?: @"";
            self.fansCheckinGeneration = [self.fansCheckinSnapshot[@"generation"] unsignedIntegerValue];
        }
        BOOL current = [self fansCheckinScopeCurrent];
        NSInteger minutes = [self.fansCheckinSnapshot[@"minutes"] integerValue];
        NSArray *selected = self.fansCheckinSnapshot[@"selected"] ?: @[];
        NSMutableArray *anchors = [NSMutableArray new];
        NSString *today = DY778FCDay(NSDate.date);
        if (current) for (NSDictionary *entry in DY778FCVisibleMembers(self.fansCheckinSnapshot[@"entries"], selected, self.featureQuery)) {
            if (![entry isKindOfClass:NSDictionary.class]) continue;
            NSString *uid = entry[@"uid"];
            if (![uid isKindOfClass:NSString.class] || !uid.length) continue;
            NSDictionary *result = self.fansCheckinSnapshot[@"results"][uid];
            NSString *detail = [selected containsObject:uid] ? @"已選擇 · 點擊取消" : @"未選擇 · 點擊加入每日計劃";
            if ([result[@"message"] isKindOfClass:NSString.class] && [result[@"message"] length])
                detail = [detail stringByAppendingFormat:@"\n最近結果 %@ · %@", result[@"day"] ?: @"", [result[@"state"] isEqual:@"success"] ? @"粉絲團已簽到" : result[@"message"]];
            if ([result[@"state"] isEqual:@"success"] && [result[@"day"] isEqual:today]) detail = [@"✓ 今日已簽到 · " stringByAppendingString:detail];
            NSString *memberDetail = DY778FCMemberDisplayDetail(entry);
            if (memberDetail.length) detail = [detail stringByAppendingFormat:@"\n%@", memberDetail];
            NSMutableDictionary *card = [DY778Row(entry[@"name"] ?: uid, detail, @"fansCheckinAnchor", uid, @"person.crop.circle") mutableCopy];
            card[@"avatarURLs"] = [entry[@"avatarURLs"] isKindOfClass:NSArray.class] ? entry[@"avatarURLs"] : @[];
            [anchors addObject:card];
        }
        NSDictionary *roster = [self.fansCheckinSnapshot[@"roster_refresh"] isKindOfClass:NSDictionary.class] ? self.fansCheckinSnapshot[@"roster_refresh"] : @{};
        NSString *rosterMessage = [roster[@"message"] isKindOfClass:NSString.class] ? roster[@"message"] : nil;
        NSString *refreshDetail = !current ? @"帳號已變化，請返回後重新進入。" : self.fansRosterLoading ? (rosterMessage.length ? rosterMessage : self.fansRosterMessage) : (self.fansRosterMessage.length ? self.fansRosterMessage : rosterMessage);
        [anchors insertObject:DY778Row(self.fansRosterLoading ? @"正在重新整理已有名單…" : @"重新整理已有名單", refreshDetail.length ? refreshDetail : @"讀取目前帳號已有粉絲團；未完整取得時保留已有名單與選擇。", @"action", @"fansCheckin.refreshRoster", @"arrow.clockwise") atIndex:0];
        if (anchors.count == 1) [anchors addObject:DY778Row(current ? (self.featureQuery.length ? @"沒有匹配的主播" : @"暫無已有主播") : @"帳號已變化", current ? (self.featureQuery.length ? @"試試其他暱稱或 UID。" : @"取得目前帳號已有粉絲團名單後，將在這裡顯示；可先設定每日時間。") : @"請返回後重新進入，目前頁面不會修改其他帳號的計劃。", @"info", @"fansCheckin.empty", @"person.crop.circle.badge.exclamationmark")];
        NSString *status = [self.fansCheckinSnapshot[@"status"] isKindOfClass:NSString.class] ? self.fansCheckinSnapshot[@"status"] : @"執行狀態以實際簽到結果為準；未取得名單時等待名單就緒。";
        BOOL catchingUp = [self.fansCheckinSnapshot[@"catching_up"] boolValue];
        [anchors insertObject:DY778Row(catchingUp ? @"正在補簽" : @"一鍵補簽已選主播",
            catchingUp ? @"逐個核對當日狀態並處理可免費補簽的主播" : @"先重新整理名單，再跳過已簽到與不符合免費簽到條件的主播",
            @"action", @"fansCheckin.catchUp", @"calendar.badge.clock") atIndex:0];
        self.sections = @[
            DY778Section(@"每日計劃", @"修改即時儲存，計劃與主播選擇按目前帳號獨立儲存。", @[
                DY778Row(@"啟用自動簽到", @"每天按所選時間為已選主播執行免費簽到", @"switch", @"fansCheckin.enabled", @"calendar.badge.checkmark"),
                DY778Row(@"簽到時間", [NSString stringWithFormat:@"%02ld:%02ld · 24小時制 · 手機本地時間", (long)(minutes / 60), (long)(minutes % 60)], @"action", @"fansCheckin.time", @"clock"),
                DY778Row(@"目前狀態", current ? status : @"帳號已變化，請重新進入設定。", @"info", @"fansCheckin.status", @"info.circle")]),
            DY778Section([NSString stringWithFormat:@"主播名單 · 已選 %lu 位", (unsigned long)(current ? selected.count : 0)], @"按暱稱或 UID 搜尋，已選置頂，同組按燈牌等級排序。左滑刪除僅從本機名單和簽到計劃移除。", anchors),
            DY778Section(@"使用說明", @"僅進行免費簽到，不購買或續燈；結果以實際回執為準。", @[
                DY778Row(@"簽到結果提示", @"成功後提示「主播名粉絲團已簽到」並震動。可在 Toast 提示中心關閉。", @"nav", @"toast.preferences", @"text.bubble")])];
    } else if ([self.page isEqualToString:@"livePoints"]) {
        self.title = @"直播自動領積分";
        self.sections = @[
            DY778Section(@"自動領取", @"進入可見直播間後按下方時機檢查並領取可領積分。每輪結束後按設定間隔再查，全部領完即停止。", @[
                DY778Row(@"啟用自動領積分", @"觀看直播時靜默檢查並領取已完成任務的積分", @"switch", @"livePoints.enabled", @"star.circle"),
                DY778Row(@"後續檢查間隔", @"1–1440 分鐘，預設 1 分鐘", @"number", @"livePoints.checkMinutes", @"timer"),
                DY778Row(@"目前狀態", DY778LivePointsStatus(), @"info", @"livePoints.status", @"info.circle")]),
            DY778TimingSection(@"livePoints"),
            DY778Section(@"使用說明", @"按北京時間記錄自然日。目前帳號八檔全部確認已領後，切房或重開也不再領取；次日恢復。倒數計時和未解鎖檔位會按間隔繼續檢查，提示只統計已核對回執。", @[
                DY778Row(@"執行狀態", @"抖音切至背景或離開直播間時暫停。", @"info", @"livePoints.guide.foreground", @"iphone"),
                DY778Row(@"領取結果提示", @"可在 Toast 提示中心單獨關閉。", @"nav", @"toast.preferences", @"text.bubble")])];
    } else if ([self.page isEqualToString:@"newGroupMute"]) {
        self.title=@"群訊息提醒";
        self.sections=@[DY778Section(@"自動設定", @"預設關閉。開啟後，針對主動加入成功、收到明確入群通知或確認成員狀態變為已加入的新群，自動呼叫抖音的群訊息免打擾設定。只處理啟用後發生的入群，不批次修改已有群，也不把開啟舊群聊天當作入群。", @[
            DY778Row(@"新群自動免打擾", @"新入群成功後設定一次，手動修改優先", @"switch", @"messages.autoMuteNewGroups", @"bell.slash")]),
            DY778Section(@"摺疊群聊", @"開啟後，在抖音群設定裡摺疊某個群時，同時開啟「群主發言」「有人@我」，保留該群「已關注的群成員」名單。名單可在群設定的「以下訊息仍通知」裡調整。", @[
                DY778Row(@"摺疊時保留特殊通知", @"手動摺疊時應用，已摺疊的群維持目前設定", @"switch", @"messages.foldKeepNotifications", @"bell.badge")]),
            DY778Section(@"使用說明", @"設定成功並核對狀態後，按帳號與本次入群記錄。之後可在抖音群設定中手動解除；退群後重新加入會再按開關設定。關閉本功能不撤銷已經設好的免打擾。群資料尚未同步時短暫等待，切號或關閉時取消待處理任務。網路受限或無法確認入群時不會強行修改，可在群設定中手動開啟。抖音被系統掛起時無法獨立處理入群通知。", @[])];
    } else if ([self.page isEqualToString:@"accountSwitch"]) {
        self.title = @"帳號切換";
        self.sections = @[
            DY778Section(@"快捷入口", @"開啟後長按底欄「我」開啟抖音帳號列表，可切換已登入帳號或選擇新增帳號。普通點按「我」保持原操作。", @[
                DY778Row(@"長按我切換帳號", @"預設關閉，登入與帳號儲存使用抖音原有流程", @"switch", @"account.quickSwitch", @"person.crop.circle"),
                DY778Row(@"開啟帳號列表", @"切換已登入帳號或登入新帳號", @"action", @"account.openSwitcher", @"person.crop.circle.badge.plus")]),
            DY778Section(@"配置與記錄", @"外觀、功能開關等通用設定繼續保留。特別關注、聯絡人檔案和本地訊息記錄按帳號隔離，切回原帳號後使用該帳號原有資料。切換中暫停使用舊帳號資料；登入驗證和可儲存帳號數量遵循抖音原有規則。", @[])
        ];
    } else if ([self.page isEqualToString:@"profilePrivacy"]) {
        self.title = @"主頁與隱私";
        self.sections = @[
            DY778Section(@"主頁預設頁面", @"開啟後，下次進入使用者主頁預設顯示作品頁；仍可手動切換其他標籤。", @[
                DY778Row(@"進入主頁預設進入作品頁", @"進入主頁時優先開啟作品標籤", @"switch", @"profile.defaultWorks", @"square.grid.2x2")]),
            DY778Section(@"訪客記錄", @"開啟後阻止新發起的主頁訪客記錄上傳，不會刪除已有訪客記錄。", @[
                DY778Row(@"禁止上傳訪客記錄", @"停止本機提交新的主頁訪問記錄", @"switch", @"privacy.disableVisitUpload", @"eye.slash"),
                DY778Row(@"阻止上傳瀏覽記錄", @"阻止上傳作品瀏覽記錄，包含影片、圖文與日常", @"switch", @"privacy.disableViewUpload", @"eye.slash.fill")])
        ];
    } else if ([self.page isEqualToString:@"fans"]) {
        self.title = @"星牌查詢";
        self.sections = @[
            DY778Section(@"主頁查詢", @"開啟後，使用者主頁會顯示查詢按鈕；只展示目前可查詢且歸屬匹配的資料。", @[
                DY778Row(@"啟用星牌查詢", @"在使用者主頁查詢消費等級、粉絲燈牌與專屬會員", @"switch", @"fans.enabled", @"star.circle")]),
            DY778Section(@"主播庫", @"預設查詢已啟用主播的燈牌等級、點亮狀態與專屬會員；結果按燈牌等級降序排列，只顯示已確認的主播。", @[
                DY778Row(@"主播庫", @"全螢幕預覽 · 頭像暱稱 · 批次新增、搜尋與刪除", @"action", @"fans.library", @"person.crop.rectangle.stack")]),
            DY778Section(@"主頁粉絲資料", @"進入使用者主頁後自動查詢，並顯示在「粉絲」標題右側。", @[
                DY778Row(@"顯示消費等級", @"隨星牌查詢啟用", @"switch", @"fans.profileLevel", @"diamond"),
                DY778Row(@"等級膠囊樣式", @"全螢幕預覽 · 自訂膠囊大小、字號與配色", @"action", @"fans.levelStyle", @"paintpalette")])
        ];
    } else if ([self.page isEqualToString:@"shareParser"]) {
        self.title=@"作品解析";
        self.sections=@[
            DY778Section(@"分享欄按鈕",@"關閉開關可隱藏對應按鈕，長按任意一行拖動排序，修改立即生效。開啟解析按鈕後，「解析作品」也可參與排序。",@[
                DY778Row(@"配置分享欄按鈕",@"長按拖動排序 · 開關控制顯示 · 可新增自訂名稱",@"action",@"shareParser.hiddenTitles",@"text.alignleft"),
                DY778Row(@"顯示解析按鈕",@"與原生分享按鈕並列顯示",@"switch",@"shareParser.showParserButton",@"sparkles.rectangle.stack.fill")]),
            DY778Section(@"分享防誤建群", @"預設關閉。開啟後，在分享欄多選聯絡人私信時移除「建群並傳送」，保留原生「分別傳送」並使用完整按鈕寬度。多人私信、已有群聊以及個人與群混選仍按所選對象正常傳送；不修改收件人、附言或其他建群入口。修改後重新開啟分享欄生效。", @[
                DY778Row(@"分享防誤建群", @"移除建群按鈕，原「分別傳送」鋪滿整行", @"switch", @"share.hideCreateGroup", @"person.2.slash")]),
            DY778Section(@"解析介面",@"普通作品需先設定自訂介面，清空後停止請求。請填寫以 url= 結尾的介面地址，作品連結會自動編碼附加。",@[
                DY778Row(@"自訂解析介面",DY778String(@"shareParser.endpoint").length?@"已設定自訂介面 · 點擊修改或清空":@"未設定 · 點擊填寫",@"action",@"shareParser.endpoint",@"link")]),
            DY778Section(@"彈窗外觀",@"三種樣式均適配深淺色；寬度、最大高度調整時，文字、膠囊、頭像和間距同步適配。內容較少自動收緊，內容較多可滾動；不透明度僅調整背景，保持文字清晰。",@[
                DY778Options(@"彈窗樣式",@"shareParser.style",@[@"彩色膠囊",@"簡潔描邊",@"柔和浮層"],@[@0,@1,@2]),
                DY778Range(@"彈窗寬度",@"shareParser.width",.72,.94,@"%"),DY778Range(@"彈窗最大高度",@"shareParser.height",.65,.95,@"%"),DY778Range(@"彈窗不透明度",@"shareParser.opacity",.65,1,@"%")]),
            DY778Section(@"自訂顯示內容",@"日常作品僅使用客戶端已有資料。無有效返回值時自動隱藏對應資訊。開始下載後自動收起彈窗，下載繼續進行，可繼續瀏覽影片。",@[
                DY778Row(@"顯示作者",@"頭像與抖音名稱居中，點按名稱複製",@"switch",@"shareParser.showAuthor",@"person"),DY778Row(@"顯示作者頭像",@"補取作者大圖，點擊直接儲存，Toast顯示實際尺寸並輕震動",@"switch",@"shareParser.showAvatar",@"person.crop.circle"),
                DY778Row(@"顯示作品媒體",@"點按膠囊複製 URL，使用按鈕儲存原畫；影片顯示可用的大小與幀率，實況不顯示大小",@"switch",@"shareParser.showVideo",@"photo.on.rectangle"),
                DY778Row(@"顯示作品文案",@"點按文案複製",@"switch",@"shareParser.showCaption",@"text.alignleft"),DY778Row(@"顯示作品播放量",@"預設簡寫播放量，點按切換精確數值",@"switch",@"shareParser.showViews",@"eye"),
                DY778Row(@"顯示點讚數",@"點按複製點讚數",@"switch",@"shareParser.showLikes",@"heart"),
                DY778Row(@"顯示評論數",@"點按複製評論數",@"switch",@"shareParser.showComments",@"bubble.right"),
                DY778Row(@"顯示收藏數",@"點按複製收藏數",@"switch",@"shareParser.showFavorites",@"bookmark"),
                DY778Row(@"顯示分享數",@"點按複製分享數",@"switch",@"shareParser.showShares",@"square.and.arrow.up"),
                DY778Row(@"顯示下載數",@"點按複製下載數",@"switch",@"shareParser.showDownloads",@"arrow.down.circle"),
                DY778Row(@"顯示推薦數",@"點按複製推薦數",@"switch",@"shareParser.showRecommendations",@"hand.thumbsup"),
                DY778Row(@"顯示發布時間",@"有時間戳時預設顯示到秒，點按複製",@"switch",@"shareParser.showDate",@"calendar"),DY778Row(@"顯示發布 IP 屬地",@"優先顯示省與市，點按複製",@"switch",@"shareParser.showIP",@"mappin.and.ellipse"),DY778Row(@"顯示背景音樂",@"點按膠囊複製 URL，下載後使用系統儲存介面",@"switch",@"shareParser.showMusic",@"music.note")])];
    } else if ([self.page isEqualToString:@"experimental"]) {
        self.title = @"測試功能";
        self.sections = @[
            DY778Section(@"推薦內容", @"預設關閉，僅處理首頁推薦的影片和圖文。結合廣告標記、商品關聯和推廣文案判斷，不因品牌名直接跳過。可能誤判或漏判，請按實際效果選擇是否啟用。", @[
                DY778Row(@"跳過疑似廣告", @"自動跳過疑似推廣內容 · 支援下滑回看", @"switch", @"experimental.skipAds", @"line.3.horizontal.decrease.circle")]),
            DY778Section(@"瀏覽與回看", @"已關注、點讚、收藏及自己的作品優先保留。跳過後可下滑回看；近期跳過的作品不會反覆跳過，連續跳過次數也有限制。", @[])
        ];
    } else if ([self.page isEqualToString:@"seatAudience"]) {
        self.title = @"連線主播人數";
        self.sections = @[
            DY778Section(@"線上人數", @"進入 PK 或多人跨房連線後，各位主播的線上人數顯示在對應畫面內。", @[
                DY778Row(@"顯示各房線上人數", @"在每位遠端主播畫面中顯示其房間人數，支援雙人及多人 PK", @"switch", @"seatAudience.enabled", @"person.2.fill"),
                DY778Range(@"人數重新整理間隔", @"seatAudience.refresh", 2, 10, @"秒"),
                DY778Options(@"人數格式", @"seatAudience.countFormat", @[@"精準（11,111）", @"模糊（1萬+）"], @[@"exact", @"compact"]),
                DY778Row(@"純數字顯示", @"隱藏人數前的「線上」", @"switch", @"seatAudience.digitsOnly", @"number"),
                DY778Row(@"人數口徑", @"目前主播、普通觀眾連麥和空席不顯示。沿用各房間線上數或官方約數，無資料或直播已結束時隱藏。", @"warning", @"seatAudience.scope", @"info.circle")]),
            DY778Section(@"膠囊外觀", @"首選位置放不下時，自動嘗試席位內的其他位置。", @[
                DY778Options(@"畫面內位置", @"seatAudience.position", @[@"左上角", @"左下角", @"右上角", @"右下角"], @[@"topLeft", @"bottomLeft", @"topRight", @"bottomRight"]),
                DY778Range(@"膠囊大小", @"seatAudience.scale", .75, 1.5, @"%"),
                DY778Range(@"文字大小", @"seatAudience.fontSize", 8, 16, @"pt"),
                DY778Row(@"膠囊底色", @"調整線上人數的背景顏色", @"color", @"seatAudience.backgroundColor", @"paintpalette"),
                DY778Row(@"文字顏色", @"調整數字和文字顏色", @"color", @"seatAudience.textColor", @"textformat"),
                DY778Range(@"背景不透明度", @"seatAudience.opacity", 0, 1, @"%")])];
    } else if ([self.page isEqualToString:@"liveInfo"]) {
        self.title = @"直播資訊";
        self.sections = @[
            DY778Section(@"各頁面直播卡片", @"人數與時長為一組，與遊客／帳號身份入口獨立拖動、長按固定或解除。兩組各自記住位置和固定狀態，橫豎屏分別儲存。成功後打鉤並輕震動，固定時上下滑動交給原列表。卡片停穩且資料齊全後顯示；卡片不可見或進入背景暫停重新整理。", @[
                DY778Row(@"顯示線上人數", @"無需進入直播間，查看目前可讀取的人數", @"switch", @"liveInfo.viewers", @"person.2.fill"),
                DY778Options(@"人數格式", @"liveInfo.countFormat", @[@"簡潔 · 1.2萬", @"完整 · 12345"], @[@"compact", @"exact"]),
                DY778Range(@"人數重新整理間隔", @"liveInfo.refresh", 2, 10, @"秒"),
                DY778Row(@"顯示開播時長", @"獨立於線上人數開關", @"switch", @"liveInfo.cardDuration", @"clock"),
                DY778Row(@"卡片膠囊樣式", @"對齊、上下順序、大小 · 預覽後儲存", @"action", @"liveCardAppearance", @"slider.horizontal.3"),
                DY778Row(@"恢復直播卡片位置", @"重置卡片與小頭像在橫豎屏的位置及固定狀態", @"action", @"resetLivePreviewPosition", @"arrow.uturn.backward")]),
            DY778Section(@"直播間浮層", @"預設顯示獨立膠囊，可拖動、長按固定，橫豎屏分別記憶位置。收納後在「直播工具」中按秒更新，按鈕樣式在「懸浮入口 → 入口外觀」設定。", @[
                DY778Row(@"顯示開播時長", @"顯示本場時長，不影響直播卡片", @"switch", @"liveInfo.duration", @"clock.fill"),
                DY778Row(@"收納開播時長", @"預設關閉，需同時開啟「合併懸浮入口」", @"switch", @"liveEntries.collectDuration", @"square.grid.2x2"),
                DY778Row(@"時長膠囊樣式", @"圖示、文字、大小與顏色 · 獨立預覽", @"action", @"liveClockAppearance", @"slider.horizontal.3"),
                DY778Row(@"恢復預設位置", @"同時重置橫屏和豎屏位置及固定狀態", @"action", @"resetLiveClockPosition", @"arrow.uturn.backward")]),
            DY778Section(@"顯示說明", @"線上人數以本次可讀取的資料為準，可能隨直播間重新整理節奏變化；開播時長依據房間返回的開播時間計算。小頭像自動使用更小、更淡的純文字膠囊，人數按萬/億簡寫，時長自適應縮字，拖動位置單獨記憶。卡片配色獨立於直播間浮層。", @[])];
    } else if ([self.page isEqualToString:@"livePK"]) {
        self.title = @"PK進度條";
        self.sections = @[
            DY778Section(@"比分與差值", @"需要同時開啟直播資料分析。複用本場 PK 榜單的精確分值，未確認雙方歸屬時保留官方顯示。", @[
                DY778Row(@"啟用 PK 進度條", @"己方在左，對方在右，差值跟隨紅藍交界移動", @"switch", @"livePK.enabled", @"chart.bar.fill"),
                DY778Row(@"啟用直播資料分析", @"與「直播資料」共用開關和資料來源", @"switch", @"liveAnalysis.enabled", @"chart.bar.xaxis")]),
            DY778Section(@"差值膠囊", @"交界靠近兩端時，優先保留完整比分。空間不足會暫時隱藏差值。", @[
                DY778Range(@"膠囊大小", @"livePK.scale", .75, 1.5, @"%"),
                DY778Row(@"膠囊底色", @"交界位置的膠囊背景", @"color", @"livePK.backgroundColor", @"paintpalette"),
                DY778Range(@"背景不透明度", @"livePK.opacity", 0, 1, @"%"),
                DY778Range(@"差值字號", @"livePK.fontSize", 8, 15, @"pt"),
                DY778Row(@"差值顏色", @"膠囊內的數字", @"color", @"livePK.textColor", @"textformat")]),
            DY778Section(@"兩端比分", @"預設樣式下，官方已經完整顯示的精確分會保留原樣。", @[
                DY778Range(@"比分字號", @"livePK.scoreSize", 8, 15, @"pt"),
                DY778Row(@"比分顏色", @"己方和對方的數字", @"color", @"livePK.scoreColor", @"textformat")])];
    } else if ([self.page isEqualToString:@"liveEntries"]) {
        self.title=@"懸浮入口";
        self.sections=@[
            DY778Section(@"入口管理", @"點「工具」展開已開啟的入口。開播時長預設保留獨立膠囊。請先在「直播資訊 → 直播間浮層」開啟顯示，再選擇是否收納。收納後即使隱藏文字，仍可點按查看時長。", @[
                DY778Row(@"自動貼邊", @"停穩後滑入最近的左右邊緣，隱藏一半", @"switch", @"liveEntries.snapToEdge", @"rectangle.leadinghalf.inset.filled"),
                DY778Row(@"合併懸浮入口", @"開啟後顯示一個工具入口，關閉後恢復各入口", @"switch", @"liveEntries.collect", @"square.grid.2x2.fill"),
                DY778Row(@"收納開播時長", @"預設關閉，開啟後將時長移入「直播工具」", @"switch", @"liveEntries.collectDuration", @"clock.fill"),
                DY778Range(@"收納入口閒置不透明度", @"liveEntries.opacity", .25, 1, @"%"),
                DY778Row(@"入口外觀", @"獨立設定各入口圖示、大小、文字和透明背景", @"nav", @"liveEntries.appearance", @"paintbrush.pointed"),
                DY778Row(@"恢復入口位置", @"恢復各入口和收納入口在橫豎屏的位置", @"action", @"liveEntries.resetPosition", @"arrow.uturn.backward")]),
            DY778Section(@"使用方式", @"自動貼邊為所有直播懸浮入口的共同設定；各入口的不透明度可在對應功能頁面獨立調整，預設55%。停穩約1.8秒後收邊，切背景、查看主頁、彈窗及切換直播間後保持吸附，不自動重新展開。手動點擊或拖動入口時恢復完整顯示。工具選單點空白處或關閉按鈕收起，直播空白處雙指雙擊仍可顯隱全部入口。", @[])];
    } else if ([self.page isEqual:@"liveEntries.appearance"]) {
        self.title=@"入口外觀";
        NSMutableArray *rows=[NSMutableArray new];
        for (NSDictionary *item in DY778LiveEntryAppearanceItems()) {
            NSString *identifier=item[@"key"];
            BOOL custom=DY778LiveEntryCustomizedIcon(identifier,nil)!=nil;
            NSString *detail=DY778LiveEntryTextHidden(identifier) ? @"僅顯示圖示" : DY778LiveEntryTransparent(identifier) ? @"透明背景" :
                (custom ? @"自訂圖示" : @"預設外觀");
            [rows addObject:DY778Row(item[@"name"],detail,@"entryAppearance",identifier,item[@"icon"])];
        }
        self.sections=@[DY778Section(@"懸浮按鈕",nil,rows)];
    } else if ([self.page hasPrefix:@"liveEntries.appearance."]) {
        NSDictionary *item=[self liveEntryAppearanceItem];
        NSString *identifier=item[@"key"];
        self.title=item[@"name"];
        self.sections=identifier ? @[DY778Section(@"按鈕外觀",nil,@[
            DY778Row(self.entryIconLoading ? @"正在讀取圖片…" : @"從相簿選擇",@"PNG、GIF、APNG，保留透明區域和動畫",@"action",@"liveEntries.pickIcon",item[@"icon"]),
            DY778Row(@"從檔案匯入",@"選擇原始圖片檔案",@"action",@"liveEntries.pickFile",@"folder"),
            DY778Range(@"圖示大小",DY778LiveEntryScaleKey(identifier),.5,1.5,@"%"),
            DY778Row(@"隱藏入口文字",@"只顯示居中的圖示，收納選單同步生效",@"switch",DY778LiveEntryHideTextKey(identifier),@"textformat"),
            DY778Row(@"透明背景",@"單獨調整此入口的背景顯示",@"switch",DY778LiveEntryTransparentKey(identifier),@"circle.dashed"),
            DY778Row(@"恢復預設外觀",@"恢復此入口的圖示、大小、文字和背景",@"action",@"liveEntries.resetAppearance",@"arrow.counterclockwise")])] : @[];
    } else if ([self.page isEqualToString:@"liveIdentity"]) {
        self.title = @"直播身份";
        self.sections = @[
            DY778Section(@"直播間身份", @"可按預設設定或在直播卡片上選擇遊客／帳號身份。遊客身份使用獨立 ttwid，不能評論、點讚、關注、送禮或參與互動。身份選擇只作用於對應直播間。", @[
                DY778Row(@"隱身進入直播", @"允許預設遊客進入；預設帳號與卡片選擇按各自身份生效", @"switch", @"liveTools.stealth", @"eye.slash"),
                DY778Options(@"預設進入身份", @"liveTools.defaultIdentity", @[@"目前帳號", @"遊客"], @[@"account", @"guest"]),
                DY778Row(@"直播卡片身份入口", @"遊客／帳號膠囊可獨立拖動，長按固定或解除", @"switch", @"liveTools.cardIdentity", @"person.crop.circle.badge.checkmark"),
                DY778Row(@"卡片膠囊背景色", @"跟隨主題時可使用恢復預設", @"color", @"liveTools.cardIdentity.backgroundColor", @"paintpalette"),
                DY778Row(@"卡片選中背景色", @"遊客／帳號選中狀態", @"color", @"liveTools.cardIdentity.selectedColor", @"paintpalette"),
                DY778Row(@"卡片普通文字色", @"未選中狀態", @"color", @"liveTools.cardIdentity.textColor", @"textformat"),
                DY778Row(@"卡片選中文字色", @"建議與背景保持足夠對比", @"color", @"liveTools.cardIdentity.selectedTextColor", @"textformat"),
                DY778Range(@"卡片背景不透明度", @"liveTools.cardIdentity.backgroundOpacity", 0, 1, @"%"),
                DY778Row(@"恢復卡片膠囊配色", @"跟隨主題 · 背景 92%", @"action", @"cardIdentity.resetStyle", @"arrow.counterclockwise"),
                DY778Row(@"卡片雙指雙擊顯隱", @"雙指雙擊卡片空白處，隱藏或恢復目前卡片的插件資訊與身份入口；不改變進入身份", @"switch", @"liveTools.cardIdentity.quickHide", @"hand.tap"),
                DY778Row(@"身份切換規則", @"從卡片進入按卡片選擇；房間內上下滑切房按預設身份。入房後身份保持不變，只有手動切換才更改；切背景、下拉狀態列、查看主頁、回覆私信和小窗不會改變身份。真正退出或切到其他直播間後，下一次按入口規則重新確定。預設遊客需開啟隱身進入，卡片選擇獨立生效。", @"warning", @"liveTools.identityRules", @"exclamationmark.circle.fill"),
                DY778Row(@"取得遊客 ttwid", @"開啟獨立網頁，取得後輕點「儲存」", @"action", @"fetchGuestTTWID", @"safari"),
                DY778Row(@"遊客 ttwid", DY778LiveGuestNormalizeTTWID(DY778String(@"liveTools.ttwid")) ? @"已設定 · 點擊修改或清除" : @"未設定 · 填寫獨立遊客會話的 ttwid", @"action", @"editGuestTTWID", @"key"),
                DY778Row(@"直播間身份入口", @"獨立顯示目前身份，可手動切換，無需開啟隱身進入", @"switch", @"liveTools.identityButton", @"person.crop.circle.badge.checkmark"),
                DY778Row(@"閒置自動吸附", @"與全部直播懸浮入口共用，吸附狀態跨頁面和房間保留", @"switch", @"liveEntries.snapToEdge", @"rectangle.leadinghalf.inset.filled"),
                DY778Range(@"入口閒置不透明度", @"liveTools.identityOpacity", .25, 1, @"%"),
                DY778Row(@"自動任務按房間身份執行", @"帳號身份按已開啟的紅包、福袋、超級福袋及定時彈幕設定執行；遊客或身份切換中暫停，開關保留。切回帳號後恢復，無需關閉隱身進入。卡片與房內身份入口均獨立控制", @"warning", @"liveTools.priority", @"exclamationmark.triangle.fill")])];
    } else if ([self.page isEqualToString:@"liveTools"]) {
        self.title = @"直播定時彈幕";
        self.sections = @[
            DY778Section(@"定時彈幕", @"任務只在目前前景直播間執行，切房、離開、進入背景、切換帳號或關閉總開關都會停止。", @[
                DY778Row(@"啟用定時彈幕", @"儲存多條預選彈幕，按所選模式定時傳送", @"switch", @"liveTools.scheduler", @"clock.badge.checkmark"),
                DY778Options(@"傳送模式", @"liveTools.sendMode", @[@"單條重複", @"順序循環", @"隨機傳送"], @[@0,@1,@2]),
                DY778Row(@"顯示懸浮入口", @"點擊彈幕圖示開啟，也可納入統一收納", @"switch", @"liveTools.floatingEntry", @"text.bubble"),
                DY778Row(@"閒置自動吸附", @"與全部直播懸浮入口共用，吸附後僅手動操作展開", @"switch", @"liveEntries.snapToEdge", @"rectangle.leadinghalf.inset.filled"),
                DY778Range(@"入口閒置不透明度", @"liveTools.schedulerOpacity", .25, 1, @"%"),
                DY778Row(@"雙指長按入口", @"空白處長按約 0.65 秒，震動後鬆手開啟", @"switch", @"liveTools.longPressEntry", @"hand.tap")]),
            DY778Section(@"入口說明", @"兩個入口獨立、立即生效，可任選一個或同時開啟。切換入口不會停止已開始的任務。彈窗右上角＋用於新增預選彈幕。", @[]),
            DY778Section(@"傳送說明", @"間隔支援 3–600 秒的整數，預設 10 秒。首次傳送會等待一個完整間隔，每次提交後提示並輕震動。背景期間不補發。", @[DY778Row(@"注意抖音風控", @"頻繁或重複傳送可能被限制，無法保證每次正常傳送。建議延長傳送間隔。", @"warning", @"liveTools.risk", @"exclamationmark.triangle.fill")])];
    } else if ([self.page isEqualToString:@"lamp"]) {
        self.title=@"燈牌助手";
        self.sections=@[DY778Section(@"自動續燈", @"僅處理已關注、已加入粉絲團且燈牌點亮的普通直播間。每天每位主播最多嘗試一次；任務已完成或報價不是 1 鑽時跳過。", @[
            DY778Row(@"自動續燈牌", @"進入符合條件的直播間後，自動花費 1 鑽完成續燈任務", @"switch", @"lamp.autoRenew", @"arrow.triangle.2.circlepath")]),
            DY778Section(@"消費說明", @"預設關閉。開啟即允許自動消費鑽石，每位符合條件的主播每天 1 鑽。確認任務完成及扣鑽後提示結果。切號、離房或背景時停止，已提交的任務當天不重複送禮。", @[])];
    } else if ([self.page isEqualToString:@"liveAnalysis"]) {
        self.title=@"直播資料分析";
        NSMutableArray *entryRows=[NSMutableArray arrayWithArray:@[
            DY778Row(@"啟用直播資料分析", @"顯示目前主播本場新增關注、線上資料和榜單", @"switch", @"liveAnalysis.enabled", @"chart.bar.fill"),
            DY778Row(@"前 9 觀眾送禮值", @"開啟直播資料分析後，顯示線上觀眾榜前 9 名送禮值，可切換原榜並重新整理", @"switch", @"liveAnalysis.audienceValues", @"person.3.fill"),
            DY778Row(@"本地禮物榜", @"開啟直播資料分析後，從本機進入直播間起記錄收到的送禮訊息。點送禮值查看禮物明細，離房清空。", @"switch", @"liveAnalysis.localGiftRank", @"gift.fill"),
            DY778Options(@"觀眾列表預設榜單", @"liveAnalysis.audienceDefault",
                @[@"前 9 貢獻榜優先", @"原榜優先", @"本地禮物榜優先"], @[@"contribution", @"original", @"local"])
        ]];
        [entryRows addObjectsFromArray:@[
            DY778Row(@"僅顯示圖示", @"收起浮窗下方的文字", @"switch", @"liveAnalysis.compact", @"rectangle.compress.vertical"),
            DY778Row(@"閒置自動吸附", @"與全部直播懸浮入口共用，吸附後僅手動操作展開", @"switch", @"liveEntries.snapToEdge", @"rectangle.leadinghalf.inset.filled"),
            DY778Range(@"入口閒置不透明度", @"liveAnalysis.entryOpacity", .25, 1, @"%"),
            DY778Row(@"恢復浮窗位置", @"恢復直播資料入口的位置", @"action", @"liveAnalysis.resetPosition", @"arrow.uturn.backward")
        ]];
        self.sections=@[
            DY778Section(@"直播間入口", @"觀眾列表預設顯示前 9 貢獻榜，也可選原榜或本地禮物榜。每次重新開啟時生效，列表內仍可手動切換。浮窗位置按橫豎屏分別儲存，雙指雙擊直播畫面可隨其他助手一起顯隱。", entryRows),
            DY778Section(@"顯示內容", @"各項資料預設全開。只改變顯示，不關閉業務或隱藏來源與錯誤提示。", @[
                DY778Row(@"自訂顯示資料", @"選擇目前主播、百強、PK、貢獻和禮物明細的顯示項目", @"nav", @"liveAnalysisDisplay", @"checklist")]),
            DY778Section(@"彈窗樣式", @"預覽並調整大小、透明度、圓角和拖動方式。", @[
                DY778Row(@"彈窗預覽與自訂", @"內容隨縮小適配，橫豎屏位置分別記憶", @"action", @"liveAnalysisAppearance", @"slider.horizontal.3")]),
            DY778Section(@"直播站點會話", @"原生榜單隨目前抖音帳號切換，網頁補充查詢使用獨立訪客標識。公開榜單載入失敗時可在下方更新訪客標識。", @[
                DY778Row(@"取得 ttwid", self.indexing ? @"" : DY778LACredentialSummary(NO), @"action", @"liveAnalysis.getVisitor", @"key.fill"),
                DY778Row(@"清除分析 ttwid", @"暫停本功能使用 ttwid", @"action", @"liveAnalysis.clearVisitor", @"trash")]),
            DY778Section(@"資料說明", @"目前主播和百強卡片顯示人氣、線上、新增粉絲、助力、累計觀看、點讚和粉絲團人數。未公開或未取得的數值保留提示，不按零展示。", @[
                DY778Row(@"觀眾送禮值範圍", @"線上觀眾榜僅顯示前 9 名送禮值，缺失資料會提示等待或暫未取得。", @"warning", @"liveAnalysis.audienceNotice", @"exclamationmark.circle"),
                DY778Row(@"禮物記錄範圍", @"僅顯示本次連線實際收到並歸屬到該使用者的禮物，早先送出的禮物可能未記錄。", @"warning", @"liveAnalysis.giftNotice", @"exclamationmark.circle"),
                DY778Row(@"人氣與貢獻的統計口徑", @"人氣按榜單原文展示，缺失值不是零", @"action", @"liveAnalysis.info", @"info.circle")])];
    } else if ([self.page isEqualToString:@"redEnvelope"]) {
        self.title = @"紅包助手";
        self.sections = @[
            DY778Section(@"啟用", @"預設只搶免費紅包。粉絲團、等級、關注、口令、送禮和不明條件均跳過。", @[
                DY778Row(@"啟用紅包助手", @"自動識別並搶目前房間符合條件的紅包", @"switch", @"redEnvelope.enabled", @"dy778.redEnvelope"),
                DY778Row(@"未中獎自動關閉", @"僅關閉明確未中獎的結果彈窗，保留中獎、待開獎和支付頁面", @"switch", @"redEnvelope.closeMiss", @"xmark.circle"),
                DY778Row(@"按目前房間身份參與", @"帳號身份按已開啟的設定自動參與；遊客或切換中暫停。開關保持原樣，切回帳號後自動恢復", @"warning", @"redEnvelope.priority", @"exclamationmark.triangle.fill")]),
            DY778Section(@"自動搶紅包", @"同一帳號在同一場直播最多自動嘗試一次 1 鑽參與。其他紅包僅在明確免費時繼續。", @[
                DY778Row(@"參與需 1 鑽的紅包", @"僅在同卡標價 1 鑽且無其他任務時嘗試一次，可自動確認本次人氣票支付。回執不明也不重複送票。", @"switch", @"redEnvelope.allowOneDiamond", @"diamond.fill"),
                DY778Range(@"操作等待時間", @"redEnvelope.delay", 0, 5, @"秒")]),
            DY778TimingSection(@"redEnvelope"),
            DY778Section(@"提醒與回饋", @"已搶表示點搶後已確認進入等待或結果狀態，不代表中獎。未確認時不會計入已搶數量；開獎結果僅按官方頁面或回執顯示。三個助手的提醒統一排隊，上一條向下淡出後再顯示下一條。", @[
                DY778Row(@"進度與結果提醒", @"顯示已搶數量、1 鑽參與與扣費提示、條件跳過及開獎結果", @"switch", @"redEnvelope.notifyResult", @"bell.badge"),
                DY778Row(@"輕觸回饋", @"確認參與後提供觸感", @"switch", @"redEnvelope.haptics", @"hand.tap")]),
            DY778Section(@"懸浮入口", @"有目前可處理的紅包時顯示，可拖動並分別記住橫豎屏位置。點按查看本場紅包；隱藏入口不關閉已開啟的任務。", @[
                DY778Row(@"顯示懸浮入口", @"在直播畫面查看紅包與參與狀態", @"switch", @"redEnvelope.showEntry", @"dy778.redEnvelope"),
                DY778Row(@"閒置自動吸附", @"與全部直播懸浮入口共用，吸附後僅手動操作展開", @"switch", @"liveEntries.snapToEdge", @"rectangle.leadinghalf.inset.filled"),
                DY778Range(@"入口閒置不透明度", @"redEnvelope.entryOpacity", .25, 1, @"%"),
                DY778Row(@"收起懸浮入口", @"收起時只顯示圖示", @"switch", @"redEnvelope.compact", @"rectangle.compress.vertical")]),
            DY778Section(@"記錄與位置", @"記錄保留已發生的操作與結果，未取得官方結果時保持待確認。恢復位置會同時重置橫屏和豎屏的紅包入口。", @[
                DY778Row(@"最近參與記錄", @"查看目前帳號近期參與、條件與官方結果", @"action", @"redEnvelopeHistory", @"clock.arrow.circlepath"),
                DY778Row(@"恢復懸浮入口位置", @"恢復直播畫面右側的預設位置", @"action", @"resetRedEnvelopePosition", @"arrow.uturn.backward")])];
    } else if ([self.page isEqualToString:@"superLucky"]) {
        self.title = @"超級福袋助手";
        self.sections = @[
            DY778Section(@"啟用", @"助手預設關閉。部分超級福袋任務可能附帶關注主播，請確認能夠接受後再啟用。啟用後只處理目前前景直播間已確認免費的任務；活動按鈕明確要求關注主播時，會按本場主播執行關注。付費、鑽石燈牌和未確認條件會跳過。", @[
                DY778Row(@"啟用超級福袋助手", @"自動讀取條件、完成免費任務並確認報名", @"switch", @"superLucky.enabled", @"gift.circle.fill") ,
                DY778Row(@"未中獎自動關閉", @"僅關閉明確未中獎的結果彈窗，保留中獎、待開獎和支付頁面", @"switch", @"superLucky.closeMiss", @"xmark.circle")]),
            DY778Section(@"自動參與", @"指定評論及已確認免費的購物粉絲團任務會自動處理。活動按鈕明確寫有「關注主播」時，助手會核驗本場主播並提交一次關注；參與任務可能附帶關注主播，請確認能夠接受後再啟用。不會偽造報名成功或自動取消已有關注。觀看時長任務會在其他條件可滿足且剩餘時間足夠時等待，達標後核對官方資格並自動參與；背景暫停計時，切房重新核對。每步按設定等待，預設0.3秒；已儲存的等待時間保持原值。切房、退背景或關閉助手會停止目前任務。", @[
                DY778Range(@"操作等待時間", @"superLucky.delay", 0, 5, @"秒")]),
            DY778TimingSection(@"superLucky"),
            DY778Section(@"提醒與回饋", @"報名經官方確認後才顯示成功對勾，不代表中獎。福袋、紅包和超級福袋提示按到達順序逐條展示，切房或退背景後取消過期提醒。", @[
                DY778Row(@"開獎前提醒", @"已在對應直播間時不彈窗", @"switch", @"superLucky.drawReminder", @"alarm"),
                DY778Row(@"提前提醒秒數", @"可輸入15–30秒，預設15秒；修改後對尚未提醒的福袋即時生效", @"number", @"superLucky.drawReminderSeconds", @"timer"),
                DY778Row(@"參與與跳過提醒", @"顯示觀看等待、報名確認與無法參與的原因", @"switch", @"superLucky.notifyResult", @"bell.badge"),
                DY778Row(@"輕觸回饋", @"開始等待觀看或確認參與時提供觸感", @"switch", @"superLucky.haptics", @"hand.tap")]),
            DY778Section(@"懸浮入口", @"和其他直播入口統一排列並避讓，可拖動、分別儲存橫豎屏位置。直播空白處雙指雙擊一起隱藏或顯示；隱藏不停止自動參與。點按開啟活動詳情彈窗。", @[
                DY778Row(@"顯示懸浮入口", @"查看獎品、開獎時間、參與條件與處理進度", @"switch", @"superLucky.showEntry", @"gift.circle"),
                DY778Row(@"閒置自動吸附", @"與全部直播懸浮入口共用，吸附後僅手動操作展開", @"switch", @"liveEntries.snapToEdge", @"rectangle.leadinghalf.inset.filled"),
                DY778Range(@"入口閒置不透明度", @"superLucky.entryOpacity", .25, 1, @"%"),
                DY778Row(@"收起懸浮入口", @"收起時只顯示圖示；等待觀看期間仍顯示倒數計時", @"switch", @"superLucky.compact", @"rectangle.compress.vertical")]),
            DY778Section(@"記錄與位置", @"參與記錄按帳號區分，合計保留最近200條活動、跳過原因和條件摘要。中獎與領取請查看官方介面。", @[
                DY778Row(@"最近參與記錄", @"查看目前帳號的活動條件與處理記錄", @"action", @"superLuckyHistory", @"clock.arrow.circlepath"),
                DY778Row(@"恢復懸浮入口位置", @"同時重置橫屏和豎屏位置", @"action", @"resetSuperLuckyPosition", @"arrow.uturn.backward")])];
    } else if ([self.page isEqualToString:@"recording"]) {
        self.title=@"拍攝增強";
        self.sections=@[
            DY778Section(@"影片拍攝時長", @"預設關閉。開啟後重新進入拍攝頁即可生效，無需因切換此開關重啟抖音。支援相機→影片及普通分段影片，拍攝上限 99999 秒（27小時46分39秒）。關閉、切到照片等其他拍攝類型或進入編輯頁時恢復原生上限。安裝新包後需完全退出並重開抖音。", @[
                DY778Row(@"延長影片拍攝", @"普通影片拍攝上限 99999 秒", @"switch", @"record.extendedDuration", @"video.badge.plus")]),
            DY778Section(@"適用範圍", @"僅擴充普通影片拍攝。照片、實況、私信拍攝、合拍、模板與已限定素材時長的模式保持原規則。實際可錄時長受裝置、空間及系統影響；編輯和發布仍以抖音允許的時長為準。", @[])];
    } else if ([self.page isEqualToString:@"aiComment"]) {
        self.title=@"AI 評論";
        self.sections=@[
            DY778Section(@"生成評論",@"點鍵盤工具列的 AI 開始分析。收起評論區後進度會繼續，重新開啟同一作品的評論區可查看結果。",@[
                DY778Row(@"啟用 AI 評論",@"",@"switch",@"aiComment.enabled",@"text.bubble"),
                DY778Options(@"評論人設",@"aiComment.personaPreset",
                    @[@"自訂",@"自然隨和",@"幽默接梗",@"暖心鼓勵",@"細節觀察",@"好奇提問",@"簡短直白",@"文藝清新",@"理性分析",@"攝影愛好者",@"美食探店",@"運動迷",@"萌寵愛好者"],
                    @[@"",@"自然隨和的普通觀眾，用中文寫一句自己的觀察，不堆表情。",
                      @"像朋友一樣接住作品裡的笑點，用一句輕鬆的俏皮話，不嘲笑人物。",
                      @"語氣溫和，指出一個具體用心之處並真誠鼓勵，不用誇張的讚美。",
                      @"留心一個容易錯過的細節，說說它給你的感受，避免複述標題。",
                      @"挑一個作品沒有解釋的細節，向作者提一個簡短又具體的問題。",
                      @"直說最有感觸的一點，儘量在十二個字內，不加表情和話題標籤。",
                      @"從畫面或文字裡挑一個意象，用平實又有畫面感的一句話寫下感受。",
                      @"根據作品給出的資訊，說一個簡明有依據的看法，拿不準的地方用疑問句。",
                      @"像愛拍照的朋友，聊構圖、光影或色彩中最出彩的一點，不猜裝置參數。",
                      @"從呈現的食材、做法或擺盤切入，口語化表達食慾，不假裝吃過。",
                      @"像一起看比賽的朋友，抓住一個動作或轉折，簡短說出當時的感受。",
                      @"從小動物的動作或表情出發，配一句有趣的內心獨白。"]),
                DY778Row(@"編輯自訂人設",DY778AISettingSummary(@"aiComment.persona"),@"action",@"aiComment.persona",@"person"),
                DY778Options(@"模型輸入",@"aiComment.mode",@[@"影片取幀 / 圖集",@"影片直傳（相容服務）",@"僅作者文案"],@[@"frames",@"video",@"text"])]),
            DY778Section(@"模型服務",@"每次點擊生成，會把人設、作者文案及所選媒體傳送給這裡配置的服務。普通圖文介面使用取幀模式，影片直傳支援 8 MB 以內的 MP4，超限改用取幀。",@[
                DY778Row(@"服務地址",DY778AISettingSummary(@"aiComment.base"),@"action",@"aiComment.base",@"network"),
                DY778Row(@"API 金鑰",DY778AISettingSummary(@"aiComment.key"),@"action",@"aiComment.key",@"key"),
                DY778Row(@"選擇模型",DY778String(@"aiComment.model").length ? DY778String(@"aiComment.model") : @"取得服務的模型列表，或手動填寫 ID",@"nav",@"aiComment.models",@"cpu"),
                DY778Options(@"思考等級",@"aiComment.reasoningEffort",@[@"模型預設",@"低",@"中",@"高"],@[@"auto",@"low",@"medium",@"high"]),
                DY778Row(@"服務餘額",self.relayLoading ? @"正在查詢…" : (self.relayStatus ?: @"點此查詢目前金鑰可查看的餘額"),@"action",@"aiComment.balance",@"creditcard")]),
            DY778Section(@"按鈕圖示",@"支援透明 PNG、GIF 和 APNG。",@[
                DY778Row(@"從相簿匯入",@"",@"action",@"aiComment.iconPhotos",@"photo"),
                DY778Row(@"從檔案匯入",@"",@"action",@"aiComment.iconFiles",@"folder"),
                DY778Row(@"恢復預設 AI 圖示",@"",@"action",@"aiComment.iconReset",@"arrow.uturn.backward")])];
    } else if ([self.page isEqualToString:@"aiComment.models"]) {
        self.title=@"選擇模型";
        self.sections=[self modelPickerSections];
    } else if ([self.page isEqualToString:@"aiComment.toolbar"]) {
        self.title=@"鍵盤工具列";
        self.sections=[self commentToolbarSections];
    } else if ([self.page isEqualToString:@"comments"]) {
        self.title = @"評論設定";
        NSArray *presetPatterns=DY778CommentPresetPatterns();
        NSArray *rules=DY778CommentSymbolRules([DY778Preferences() objectForKey:@"comments.colorSymbols"]);
        NSMutableArray *symbolRows=[NSMutableArray new];
        for (NSUInteger i=0;i<rules.count;i++) {
            NSDictionary *style=DY778CommentStyleForType([rules[i][@"type"] integerValue]);
            [symbolRows addObject:DY778Row(style[@"name"],@"",@"commentSymbol",@(i).stringValue,style[@"icon"])];
        }
        if (rules.count<8) [symbolRows addObject:DY778Row(@"新增符號組",@"為新的文字範圍選擇符號和標識",@"action",@"addCommentSymbol",@"plus.circle")];
        [symbolRows addObject:DY778Row(@"恢復預設符號",@"《》AI · 【】私信 · {}連結 · <>播放 · 「」對話 · 〔〕純藍色",@"action",@"resetCommentSymbols",@"arrow.uturn.backward")];
        self.sections = @[
            DY778Section(@"評論輸入",@"",@[
                DY778Row(@"AI 評論",@"人設、模型服務與生成入口",@"nav",@"aiComment",@"text.bubble"),
                DY778Row(@"鍵盤工具列",@"調整 AI 和原生按鈕的順序與顯示",@"nav",@"aiComment.toolbar",@"slider.horizontal.3")]),
            DY778Section(@"評論排序", @"預設關閉。開啟後重新開啟評論區即可，在右上角放大按鈕左側顯示排序圖示；切換此開關無需重啟抖音。安裝新包後需完全退出並重開抖音。可選點讚最多、回覆最多、時間最近、圖片實況或恢復預設；按目前作品記住選擇。只整理已經載入的評論，繼續下滑載入後會重新排序。圖片實況優先顯示圖片或實況評論，其餘評論保留；置頂與特殊內容保留位置，回覆隨主評論移動。", @[
                DY778Row(@"啟用評論排序", @"點讚最多 · 回覆最多 · 時間最近 · 圖片實況 · 恢復預設", @"switch", @"comments.sortEnabled", @"line.3.horizontal.decrease"),
                DY778Row(@"排序按鈕外觀", @"自訂圖示 · 保留圖片透明區域 · 透明按鈕背景", @"action", @"commentSort.appearance", @"paintpalette")]),
            DY778Section(@"正文顯示", @"預設關閉。開啟後立即展開目前可見的長評論，後續瀏覽的長評論也會自動展開。仍可點擊「收起」，在目前評論面板內不會再次自動展開您手動操作過的評論。", @[
                DY778Row(@"評論正文預設展開", @"保留原生展開與收起操作", @"switch", @"comments.enabled", @"text.alignleft")]),
            DY778Section(@"評論可見性", @"發布成功8秒後開始查詢，結果直接Toast並輕震動。", @[
                DY778Row(@"評論可見性檢測（測試）", @"獨立開關與檢測範圍說明", @"nav", @"commentVisibility", @"eye")]),
            DY778Section(@"評論文字樣式", @"用於新發布的評論和回覆正文，可與圖片、表情包或語音共發。選擇預設藍字後，直接輸入正文即可按所選標識和排列傳送，無需符號。", @[
                DY778Options(@"發布樣式", @"comments.publishColor", @[@"預設文字", @"符號標記藍字", @"預設藍字"], @[@"default", @"symbols", @"preset"])]),
            DY778Section(@"預設藍字", @"先選擇藍字標識，再選擇排列。全藍、單字交替、雙字交替、首字、尾字或首尾字均按正文順序處理；表情按一個完整字元計算，黑字沿用目前主題的普通文字顏色。原生@和時間戳保留。", @[
                DY778Row(@"藍字標識", @"AI · 私信 · 連結 · 播放 · 對話 · 純藍色", @"commentPresetType", @"comments.presetType", @"textformat"),
                DY778Options(@"藍字排列", @"comments.presetPattern", [presetPatterns valueForKey:@"name"], [presetPatterns valueForKey:@"id"])]),
            DY778Section(@"自訂藍色符號", @"每組可修改左右符號，並從帶圖示的樣式列表中選擇 AI、私信、連結、播放、對話或純藍色。可在同一條評論中組合；不同組起始符號不能重疊，巢狀和未閉合符號保留原文。", symbolRows),
            DY778Section(@"效果預覽", @"預設藍字直接輸入整句，符號模式可輸入吉吉《祝》【你】{天天}<開心>「呀」〔！〕。每條最多新增32段藍字；預設按所選排列處理正文，空白不單獨標藍，異常或超限時保留原文並提示。預覽用於核對區間，最終顏色、圖示及發布是否接受以抖音實際結果為準。", @[
                DY778Row(@"編輯範例", @"可輸入整句文字，留空恢復自動範例", @"action", @"editCommentSample", @"square.and.pencil"),
                DY778Row(@"傳送預覽", @"", @"commentPreview", @"comments.colorPreview", @"paintpalette")])
        ];
    } else if ([self.page isEqualToString:@"commentVisibility"]) {
        self.title=@"評論可見性檢測（測試）";
        self.sections=@[
            DY778Section(@"自動檢測",@"發布成功 8 秒後檢查目前帳號的評論或回覆列表，結果透過普通 Toast 提示。",@[
                DY778Row(@"啟用自動檢測",@"發布成功8秒後開始查詢，結果直接提示",@"switch",@"comments.visibilityEnabled",@"eye")]),
            DY778Section(@"執行狀態",DY778CommentVisibilityStatus(),@[]),
            DY778Section(@"\u7ed3\u679c\u542b\u4e49",@"\u7528\u300c\u300d\u6807\u51fa\u5bf9\u5e94\u8bc4\u8bba\uff0c\u8d85\u8fc7\u4e94\u4e2a\u5b57\u7b26\u53ea\u663e\u793a\u5f00\u5934\u3002\u53ef\u89c1\u6216\u4e0d\u53ef\u89c1\u4ec5\u6307\u672c\u6b21\u67e5\u8be2\u7684\u9996\u5c4f\u5217\u8868\uff1b\u8bfb\u53d6\u5931\u8d25\u65f6\u63d0\u793a\u6682\u65e0\u6cd5\u5224\u65ad\u3002",@[])];
    } else if ([self.page isEqualToString:@"confirm"]) {
        self.title = @"操作確認";
        self.sections = @[
            DY778Section(@"作品互動", @"執行或取消對應操作前顯示緊湊確認彈窗。選擇暫不操作不會改變狀態；等待確認期間若內容已切換，本次操作會取消。", @[
                DY778Row(@"點讚確認", @"作品點讚與取消點讚", @"switch", @"confirm.like", @"heart"),
                DY778Row(@"收藏確認", @"收藏與取消收藏", @"switch", @"confirm.favorite", @"bookmark"),
                DY778Row(@"關注確認", @"關注與取消關注", @"switch", @"confirm.follow", @"person.badge.plus")]),
            DY778Section(@"評論互動", @"適用於評論和回覆，分別確認點讚、點踩及其取消操作。", @[
                DY778Row(@"評論點讚確認", @"點讚前確認，已點讚時確認取消", @"switch", @"confirm.commentLike", @"hand.thumbsup"),
                DY778Row(@"評論點踩確認", @"點踩前確認，已點踩時確認取消", @"switch", @"confirm.commentDislike", @"hand.thumbsdown")])];
    } else if ([self.page isEqualToString:@"edit"]) {
        self.title = @"編輯歷史";
        self.sections = @[
            DY778Section(@"記錄對方的編輯", @"與訊息防撤回獨立開關。開啟後記錄本機實際收到的訊息版本；聊天資訊頁可單獨管理每個會話。", @[
                DY778Row(@"記錄編輯歷史", @"保留原文和收到的編輯版本", @"switch", @"edit.enabled", @"pencil.circle"),
                DY778Row(@"編輯歷史標記", @"訊息旁顯示入口，點按直達該條歷史", @"switch", @"edit.badge", @"text.badge.plus"),
                DY778Row(@"標記文字", @"自訂文字或表情，後方顯示已留存編輯次數", @"action", @"edit.badgeText", @"character.cursor.ibeam"),
                DY778Options(@"標記位置", @"edit.position", @[@"緊貼訊息右側", @"訊息下方", @"訊息上方"], @[@"right", @"below", @"above"]),
                DY778Row(@"聊天資訊頁入口", @"查看目前會話的全部編輯記錄", @"switch", @"edit.archiveEntry", @"clock.arrow.circlepath")]),
            DY778Section(@"查看歷史", @"按會話、訊息和版本整理，區分原訊息傳送時間、編輯時間和本機接收時間。首次接收時已編輯的訊息會註明原文未取得。", @[
                DY778Row(@"查看編輯歷史", @"原文、各次編輯、最近變化與會話統計", @"action", @"editArchive", @"clock.arrow.circlepath")]),
            DY778Section(@"編輯訊息外觀", @"底色開關預設關閉，關閉時保持原來的氣泡顏色。僅調整原本有背景的氣泡；透明表情、圖片和影片畫面保持原樣。同一條訊息也已撤回時，已開啟的撤回底色優先。", @[
                DY778Row(@"自訂編輯氣泡底色", @"獨立控制，不影響撤回氣泡設定", @"switch", @"edit.tintBubble", @"paintbrush.pointed"),
                DY778Row(@"編輯氣泡顏色", @"上方預覽即時顯示樣式", @"color", @"edit.bubbleColor", @"eyedropper")]),
            DY778Section(@"編輯提醒", @"預設關閉。僅提醒本機已留存訊息的新編輯版本，首次載入時已編輯的舊訊息不提醒。前景顯示卡片，背景實際收到事件時傳送本地通知；點按直達該條歷史。", @[
                DY778Row(@"對方編輯時提醒", @"僅對已開啟編輯歷史的會話生效", @"switch", @"edit.notifications", @"bell.badge"),
                DY778Row(@"提醒顯示訊息摘要", @"預設不顯示正文，開啟後顯示最新留存內容", @"switch", @"edit.notificationPreview", @"text.bubble"),
                DY778Row(@"通知狀態", @"檢查系統權限與背景提醒說明", @"action", @"notificationStatus", @"bell")]),
            DY778Section(@"記錄保留", @"0 表示不限。版本僅儲存在本機；應用離線、掛起或未啟用期間的版本無法補回。", @[
                DY778Row(@"歷史儲存天數", @"按最近編輯或留存時間計算", @"number", @"edit.retentionDays", @"calendar"),
                DY778Row(@"訊息數量上限", @"每條訊息的多個版本一起保留", @"number", @"edit.maxRecords", @"list.number")]),
            DY778Section(@"管理記錄", DY778EditHistoryStatus(), @[
                DY778Row(@"清空編輯歷史", @"僅清空目前帳號，可在歷史內按會話刪除", @"danger", @"clearEdits", @"trash")])];
    } else if ([self.page isEqualToString:@"recall"]) {
        self.title = @"訊息留存";
        self.sections = @[
            DY778Section(@"按會話留存", @"開啟總開關後，所有會話預設啟用。聊天右上角 ··· → 本會話防撤回，可以單獨關閉或開啟，修改立即生效。", @[
                DY778Row(@"訊息防撤回", @"保留本機已接收到的對方訊息", @"switch", @"recall.enabled", @"arrow.uturn.backward.circle.fill"),
                DY778Row(@"撤回標記", @"顯示已撤回狀態，點按查看記錄", @"switch", @"recall.badge", @"text.badge.checkmark"),
                DY778Row(@"標記文字", @"預設為已撤回，可自訂文字或表情", @"action", @"recall.badgeText", @"character.cursor.ibeam"),
                DY778Options(@"標記位置", @"recall.position", @[@"緊貼訊息右側", @"訊息下方", @"訊息上方"], @[@"right", @"below", @"above"]),
                DY778Row(@"聊天資訊頁記錄入口", @"在會話設定中查看對應的撤回記錄", @"switch", @"recall.archiveEntry", @"tray.full")]),
            DY778Section(@"查看留存", @"按聯絡人和群聊整理，作品卡片直接開啟對應原作品。", @[
                DY778Row(@"已撤回的訊息", @"按會話查看文字、圖片、表情與作品", @"action", @"archive", @"person.2")]),
            DY778Section(@"撤回提醒", @"僅提醒已開啟防撤回的會話。前景顯示訊息卡片；背景收到事件時傳送系統通知。抖音被系統掛起或關閉時，插件不能獨立接收新訊息。", @[
                DY778Row(@"對方撤回時提醒", @"前景提醒卡片 · 背景系統通知", @"switch", @"recall.notifications", @"bell.badge"),
                DY778Row(@"提醒顯示訊息摘要", @"允許在通知中顯示已儲存的文字或作品標題", @"switch", @"recall.notificationPreview", @"text.bubble"),
                DY778Row(@"通知狀態", @"檢查系統權限與背景提醒說明", @"action", @"notificationStatus", @"bell")]),
            DY778Section(@"撤回訊息外觀", @"預設保留原氣泡皮膚。開啟普通氣泡後，只替換文字訊息的皮膚裝飾；自訂撤回顏色開啟時優先使用該顏色。表情、圖片和影片保持原樣。右側同時顯示時間與標記時，自動上下排列。", @[
                DY778Row(@"撤回後使用普通氣泡", @"預設保留皮膚；開啟後恢復純色氣泡", @"switch", @"recall.plainBubbleOnSkin", @"circle.lefthalf.filled"),
                DY778Row(@"自訂撤回氣泡底色", @"讓保留的訊息更容易辨認", @"switch", @"recall.tintBubble", @"paintbrush.pointed"),
                DY778Row(@"撤回氣泡顏色", @"選擇適合目前聊天背景的顏色", @"color", @"recall.bubbleColor", @"eyedropper")]),
            DY778Section(@"記錄保留", @"儲存訊息正文及分享評論首次收到的文字和作者。預設天數和數量均為 0，不自動刪除；手動清理或主動設定限制仍會刪除記錄。作品及媒體能否開啟取決於原內容。", @[
                DY778Row(@"記錄儲存天數", @"0 表示永久儲存，直到手動清理", @"number", @"recall.retentionDays", @"calendar"),
                DY778Row(@"記錄數量上限", @"0 表示不限制條數", @"number", @"recall.maxRecords", @"list.number")]),
            DY778Section(@"管理本機空間", @"也可以在聯絡人記錄中只清理一個會話。以下操作僅影響目前帳號，清理前會再次確認。", @[
                DY778Row(@"記錄統計", @"查看目前帳號的撤回記錄和會話數量", @"action", @"storageStats", @"externaldrive"),
                DY778Row(@"清空目前帳號記錄", @"刪除全部本地訊息記錄", @"danger", @"clearArchive", @"trash")])
        ];
    } else if ([self.page isEqualToString:@"time"]) {
        self.title = @"時間標籤";
        self.sections = @[
            DY778Section(@"顯示", @"僅真實聊天訊息顯示時間；系統提示、商家評價和其他非訊息內容不加標籤。隨收發貼邊時，收到的在右，發出的在左。長文本或卡片旁邊空間不足時單獨預留一行，上下位置同樣預留，不越出訊息行邊界。", @[
                DY778Row(@"顯示訊息時間", @"支援文字、圖片、語音、影片、表情和分享等聊天訊息", @"switch", @"time.enabled", @"clock"),
                DY778Row(@"隱藏原生時間提示", @"自訂時間開啟時生效", @"switch", @"time.hideOfficial", @"eye.slash"),
                DY778Options(@"標籤位置", @"time.position", @[@"隨收發貼邊", @"氣泡下方", @"氣泡上方"], @[@"right", @"below", @"above"])]),
            DY778Section(@"時間格式", @"智慧日期會區分今天、昨天和更早日期。自訂格式使用 Apple 日期格式，例如 HH:mm:ss、MM-dd HH:mm。", @[
                DY778Options(@"時間樣式", @"time.format", @[@"14:26", @"14:26:08", @"10-30 14:26", @"2026-10-30 14:26:08"], @[@"HH:mm", @"HH:mm:ss", @"MM-dd HH:mm", @"yyyy-MM-dd HH:mm:ss"]),
                DY778Row(@"自訂格式", @"編輯並即時預覽效果", @"action", @"customFormat", @"character.cursor.ibeam"),
                DY778Row(@"智慧日期", @"讓不同時段一眼可辨", @"switch", @"time.smartDate", @"calendar")]),
            DY778Section(@"標籤外觀", @"上方預覽會隨設定更新。顏色在不同背景下會調整可讀性。", @[
                DY778Range(@"文字大小", @"time.fontSize", 9, 17, @"pt"),
                DY778Row(@"文字顏色", @"選擇自訂文字顏色", @"color", @"time.color", @"eyedropper"),
                DY778Row(@"膠囊背景", @"增強複雜聊天背景下的辨識度", @"switch", @"time.background", @"capsule"),
                DY778Range(@"標籤不透明度", @"time.opacity", .35, 1, @"%")])
        ];
    } else if ([self.page isEqualToString:@"lucky"]) {
        self.title = @"福袋助手";
        self.sections = @[
            DY778Section(@"進入直播後開始", @"普通福袋預設只處理免費評論和報名。確認模式先展示本場條件，自動模式按下方授權執行。超級福袋請使用獨立的超級福袋助手。", @[
                DY778Row(@"啟用福袋助手", @"只處理你目前正在觀看的直播間", @"switch", @"lucky.enabled", @"gift"),
                DY778Row(@"未中獎自動關閉", @"僅關閉明確未中獎的結果彈窗，保留中獎、待開獎和支付頁面", @"switch", @"lucky.closeMiss", @"xmark.circle"),
                DY778Options(@"參與方式", @"lucky.mode", @[@"確認後參與", @"自動參與"], @[@"confirm", @"auto"]),
                DY778Row(@"開獎前提醒", @"已在對應直播間時不彈窗", @"switch", @"lucky.drawReminder", @"alarm"),
                DY778Row(@"提前提醒秒數", @"可輸入15–30秒，預設15秒；修改後對尚未提醒的福袋即時生效", @"number", @"lucky.drawReminderSeconds", @"timer"),
                DY778Row(@"發現福袋時彈窗", @"確認模式顯示；點 X 後僅目前直播間不再提醒", @"switch", @"lucky.prompt", @"rectangle.on.rectangle"),
                DY778Range(@"操作等待時間", @"lucky.delay", .5, 5, @"秒")]),
            DY778TimingSection(@"lucky"),
            DY778Section(@"額外參與條件", @"兩項獨立，預設關閉。粉絲團步驟僅限明確標價 1 鑽的新加入；實際扣費以官方記錄為準，等級不足或無法核實條件時跳過。", @[
                DY778Row(@"加入粉絲團（1 鑽）", @"自動模式下，按條件評論後可花 1 鑽入團。遇到本場對應的支付提示會選擇「確認並不再提醒」，官方後續可能不再提醒。", @"switch", @"lucky.allowFanJoin", @"star.circle"),
                DY778Row(@"允許自動關注主播", @"關閉時攔截關注條件並跳過本場；預設關閉。開啟後僅在目前福袋面板出現明確的關注步驟時執行。", @"switch", @"lucky.allowFollow", @"person.badge.plus")]),
            DY778Section(@"直播裡的提示", @"已有本主播有效燈牌且等級達標時繼續報名；未達標時提醒跳過，資格查詢失敗會單獨說明。同場不重複提醒，詳細結果可在記錄中查看。", @[
                DY778Row(@"直播懸浮入口", @"小型入口可拖動，點按查看本場福袋", @"switch", @"lucky.showStatus", @"waveform.path"),
                DY778Row(@"閒置自動吸附", @"與全部直播懸浮入口共用，吸附後僅手動操作展開", @"switch", @"liveEntries.snapToEdge", @"rectangle.leadinghalf.inset.filled"),
                DY778Range(@"入口閒置不透明度", @"lucky.entryOpacity", .25, 1, @"%"),
                DY778Row(@"收起懸浮入口", @"收起時只顯示圖示，長按切換展開狀態", @"switch", @"lucky.compact", @"rectangle.compress.vertical"),
                DY778Row(@"輕觸回饋", @"需要處理或參與確認時提供觸感", @"switch", @"lucky.haptics", @"hand.tap")]),
            DY778Section(@"離開直播後", @"歷史只記錄已經發生的操作與結果，退出房間後不會繼續執行舊任務。", @[
                DY778Row(@"最近參與記錄", @"查看房間、獎品、時間與參與狀態", @"action", @"luckyHistory", @"clock.arrow.circlepath")])
        ];
    } else if ([self.page isEqualToString:@"liveLike"]) {
        self.title = @"直播自動點讚";
        self.sections = @[
            DY778Section(@"雙擊開始本輪", @"開啟後，在正在觀看的直播畫面雙擊，按設定次數逐次點讚，提交完成後停止。再次雙擊、離開直播、切到背景或關閉開關會結束本輪，返回後需重新雙擊。", @[
                DY778Row(@"啟用自動點讚", @"保留原有雙擊操作，每次手動開始", @"switch", @"liveLike.enabled", @"hand.thumbsup"),
                DY778Row(@"每輪點讚次數", @"1–9999 次，預設 100 次", @"number", @"liveLike.target", @"number")]),
            DY778Section(@"點讚節奏", @"點讚間隔支援 0.1–2 秒，預設 0.3 秒。每完成 20 次自動點讚，將下一次間隔調整為設定的休息時間（0.5–3 秒，預設 1 秒），且不短於點讚間隔；等待提交回饋時可能更久。修改次數或節奏會結束正在進行的任務；特效開關可即時切換。", @[
                DY778Range(@"點讚間隔", @"liveLike.interval", .1, 2, @"秒"),
                DY778Range(@"每 20 次休息", @"liveLike.pause", .5, 3, @"秒"),
                DY778Row(@"恢復推薦節奏", @"間隔 0.3 秒，每 20 次休息 1 秒；升級保留已有自訂值", @"action", @"liveLike.resetPace", @"arrow.counterclockwise")]),
            DY778Section(@"次數與顯示", @"頂部僅顯示「自動點讚中 已執行次數/目標次數」，不包含觸發時的手動雙擊。達到目標後等待本輪提交結果，確認完成後提示自動收起。直播間總數還包含其他觀眾的點讚，並受重新整理節奏和平台計數規則影響，實際增量以直播間顯示為準。網路異常、提交受限或長時間未收到回饋時會停止本輪。\n\n間隔和休息時間越短、連續使用越頻繁，越容易觸發抖音的頻率限制或風控，可能出現限制、延遲、少計，甚至總點讚數不變。頂部進度表示本機執行次數，不等於伺服器新增點讚數。建議優先使用預設節奏，按需設定次數；如遇異常，可延長間隔或休息時間、稍後再試。次數上限與短暫停頓用於控制連續操作，不代表免受風控。", @[
                DY778Row(@"遮蔽點讚特效", @"隱藏直播間點擊愛心、飄心及連擊特效，獨立生效，保留點讚計數與進度", @"switch", @"liveLike.hideEffects", @"eye.slash"),
                DY778Row(@"單行進度", @"顯示本輪已執行次數，提交確認完成後自動收起。", @"info", @"liveLike.progress", @"info.circle")])
        ];
    } else if ([self.page isEqualToString:@"autoPlay"]) {
        self.title = @"自動播放";
        NSMutableArray *sections = [NSMutableArray arrayWithObject:
        DY778Section(@"\u81ea\u52a8\u64ad\u653e", @"\u603b\u5f00\u5173\u53ca\u5404\u9875\u9762\u8303\u56f4\u9ed8\u8ba4\u5173\u95ed\u3002\u8bf7\u5f00\u542f\u603b\u5f00\u5173\u5e76\u9009\u62e9\u9700\u8981\u8fde\u64ad\u7684\u9875\u9762\uff1b\u4f5c\u54c1\u7ed3\u675f\u540e\u5c3d\u5feb\u5207\u6362\uff0c\u5c55\u5f00\u8bc4\u8bba\u5217\u8868\u65f6\u505c\u7559\u5f53\u524d\u4f5c\u54c1\u3002", @[
            DY778Row(@"啟用自動播放", @"與播完自動暫停互斥，切換前會請你確認", @"switch", @"autoPlay.enabled", @"play.circle")])];
        if (DY778Bool(@"autoPlay.enabled")) {
            [sections addObject:DY778Section(@"播放範圍", @"各頁面可獨立選擇。搜尋頁僅在開啟單條作品後連播。", @[
                DY778Row(@"推薦頁", @"首頁推薦的作品", @"switch", @"autoPlay.recommend", @"house"),
                DY778Row(@"搜尋頁", @"從搜尋結果開啟的作品", @"switch", @"autoPlay.search", @"magnifyingglass"),
                DY778Row(@"個人主頁", @"從自己或他人主頁開啟的作品", @"switch", @"autoPlay.profile", @"person.crop.circle")])];
            [sections addObject:DY778Section(@"直播卡片", @"在選中的頁面遇到直播卡片時，停留指定時間後繼續下一條。", @[
                DY778Options(@"卡片停留時間", @"autoPlay.liveSeconds",
                    @[@"3 秒", @"4 秒", @"5 秒", @"6 秒", @"7 秒", @"8 秒", @"9 秒", @"10 秒", @"11 秒", @"12 秒", @"13 秒", @"14 秒", @"15 秒"],
                    @[@3, @4, @5, @6, @7, @8, @9, @10, @11, @12, @13, @14, @15])])];
        }
        self.sections = sections;
    } else if ([self.page isEqualToString:@"playbackScale"]) {
        self.title=@"播放介面比例";
        self.sections=@[DY778Section(@"大小調整", @"100% 為原始大小，調整後即時生效。", @[
            DY778Row(@"啟用播放介面比例", @"關閉立即恢復原始大小，保留下方自訂比例", @"switch", @"playbackScale.enabled", @"switch.2"),
            DY778Range(@"右側欄", @"playbackScale.right", .5, 1.5, @"%"),
            DY778Range(@"暱稱", @"playbackScale.nickname", .5, 1.5, @"%"),
            DY778Range(@"文案", @"playbackScale.caption", .5, 1.5, @"%")]),
            DY778Section(@"", @"", @[DY778Row(@"恢復原始比例", @"三項恢復為 100%", @"action", @"playbackScale.reset", @"arrow.counterclockwise")])];
    } else if ([self.page isEqualToString:@"playback"]) {
        self.title = @"影片播放";
        self.sections = @[
            DY778Section(@"播放結束", @"暫停後可手動重播或切換下一條。", @[
                DY778Row(@"播完自動暫停", @"與自動播放互斥，切換前會請你確認", @"switch", @"playback.stopAtEnd", @"pause.circle")]),
            DY778Section(@"廣告章節", @"依據影片的原生廣告章節標記，只跳過確認的廣告章節。跳過成功後顯示提示，繼續播放並同步彈幕；未標記或時間無效的章節不處理。", @[
                DY778Row(@"自動跳過廣告章節", @"跳過影片進度條中明確標記的廣告章節", @"switch", @"playback.skipAdChapters", @"forward.end")]),
            DY778Section(@"文案標籤", @"預設關閉。開啟後保留作品文案和標籤文字，阻止文案標籤跳轉搜尋；@使用者和文案展開仍可使用。關閉後恢復原有點擊行為。", @[
                DY778Row(@"文案標籤禁止跳轉搜尋", @"保留文字顯示，阻止點擊標籤進入搜尋", @"switch", @"caption.disableSearchJump", @"text.badge.minus")]),
            DY778Section(@"背景播放", @"預設關閉。僅在抖音影片或非互動直播轉入背景時嘗試共播。通話、錄音和連麥除外；系統或其他應用仍可能中斷播放。", @[
                DY778Row(@"背景音訊共播", @"在普通影片或非互動直播播放時提前允許混音，切背景後保留。需抖音本身支援背景播放。", @"switch", @"playback.backgroundMix", @"speaker.wave.2")]),
            DY778Section(@"聲音增強", @"支援 +30%–+300% 整數自訂，首次啟用後如未生效請切換影片。僅用於前景普通播放，草稿、拍攝與剪輯保留原聲。+30%為壓縮前1.3倍、+100%為2倍、+300%為4倍。高增益會壓縮峰值，可能改變音色或產生失真；建議從 +30% 開始按需調整。實際響度受音源和裝置限制，保留靜音與麥克風輸入。", @[
                DY778Options(@"播放音量增強", @"playback.audioBoost", @[@"停用", @"+30%", @"+50%", @"+100%", @"+150%", @"+200%", @"自訂…"], @[@0, @30, @50, @100, @150, @200, @-1]),
                DY778Row(@"聲音增強狀態", @"查看實際取樣變化與累計處理情況", @"action", @"audioBoostStatus", @"waveform")]),
            DY778Section(@"推薦低讚過濾", @"預設關閉。開啟後過濾首頁後續推薦中點讚數低於門檻的作品，等於門檻保留；不會改動已顯示的作品。直播卡片、未知點讚數和明確的非推薦來源保留。若一批作品全部低於門檻，保留其中最高讚的一條，避免空白頁或反覆請求；門檻越高，可見內容越少。", @[
                DY778Row(@"推薦過濾低讚", @"僅首頁推薦，按目前取得的作品點讚數判斷", @"switch", @"feed.lowLikes.enabled", @"line.3.horizontal.decrease.circle"),
                DY778Row(@"最低點讚數", @"支援 1–1000000000 的整數，預設 1000", @"number", @"feed.lowLikes.minimum", @"hand.thumbsup")]),
            DY778Section(@"預設播放速度", @"僅對影片作品生效，直播和圖文不調整。長按加速期間優先使用長按速度。", @[
                DY778Row(@"啟用預設倍速", @"影片作品使用所選倍速", @"switch", @"playback.defaultEnabled", @"play.circle"),
                DY778Options(@"預設倍速", @"playback.defaultRate", @[@"1.25×", @"2×", @"2.5×", @"3×"], @[@1.25, @2, @2.5, @3]),
                DY778Row(@"自訂預設倍速", @"支援 1×–3×，最多兩位小數", @"action", @"customDefaultPlaybackRate", @"speedometer")]),
            DY778Section(@"長按倍速", @"使用抖音原有的長按加速手勢，可按習慣設定播放速度。", @[
                DY778Row(@"自訂長按倍速", @"使用抖音原有的長按加速手勢", @"switch", @"playback.longPressEnabled", @"hand.point.up.left"),
                DY778Options(@"長按速度", @"playback.longPressRate", @[@"1×", @"1.25×", @"1.5×", @"2×", @"2.5×", @"3×"], @[@1, @1.25, @1.5, @2, @2.5, @3]),
                DY778Row(@"自訂速度", @"支援 1×–3×，最多兩位小數，預設 2×", @"action", @"customPlaybackRate", @"speedometer")]),
            DY778Section(@"瀏覽與佈局", @"開啟全螢幕或選擇透明底欄後，豎屏作品和普通單主播直播卡片的畫面會延伸到底部。PK、多人連線、觀眾連麥、帶邊距的直播卡片和進入後的直播間沿用原佈局。透明底欄也適用於圖文實況、朋友日常和頂部頻道切換。圖片縮放、搜尋預覽和小窗保持原佈局。", @[
                DY778Row(@"首頁重按保留作品", @"再次點按底欄「首頁」時保留目前作品", @"switch", @"playback.keepHomeOnRetap", @"hand.tap"),
                DY778Row(@"停用下拉重新整理推薦頻道", @"關閉推薦頻道的下拉重新整理和提示，仍可上下滑動切換作品", @"switch", @"playback.disableRecommendPullRefresh", @"arrow.down.circle"),
                DY778Row(@"首頁保持單列", @"隱藏首頁雙列入口，關閉點按和捏合進入雙列瀏覽", @"switch", @"playback.disableHomeDoubleColumn", @"rectangle.portrait"),
                DY778Row(@"禁止自動進入直播", @"禁止直播卡片倒數計時結束自動進房，手動進入正常", @"switch", @"playback.blockAutoLive", @"video.slash"),
                DY778Row(@"隱藏進入直播", @"隱藏直播卡片上的進房提示，倒數計時由上方開關控制", @"switch", @"playback.hideLiveEntryTip", @"eye.slash"),
                DY778Row(@"不再推薦看過的影片", @"僅影響首頁推薦，按目前帳號在本機記錄最近瀏覽作品", @"switch", @"feed.seen.enabled", @"eye.slash"),
                DY778Row(@"放大瀏覽時鎖定作品", @"僅在雙指放大後的瀏覽介面禁止上下滑切換作品；退出後恢復，預設關閉", @"switch", @"playback.pinchLock", @"lock.rectangle"),
                DY778Row(@"分區橫滑", @"按手指按下位置劃分上下半屏，同次滑動保持動作；最右側頻道沿用官方左滑，圖文和控制項優先", @"switch", @"playback.splitHorizontalSwipe", @"hand.draw"),
                DY778Options(@"上半屏左滑", @"playback.upperLeftSwipe", @[@"切換導覽列", @"進入作者主頁"], @[@"tabs", @"profile"]),
                DY778Options(@"下半屏左滑", @"playback.lowerLeftSwipe", @[@"切換導覽列", @"進入作者主頁"], @[@"tabs", @"profile"]),
                DY778Row(@"啟用全螢幕播放", @"畫面延伸至螢幕底部，開啟立即生效，關閉恢復佈局", @"switch", @"playback.homeFullscreen", @"arrow.up.left.and.arrow.down.right"),
                DY778Options(@"底欄背景", @"playback.tabBarStyle", @[@"預設", @"透明", @"磨砂"], @[@0, @1, @2]),
                DY778Row(@"隱藏底欄紅點", @"隱藏底欄紅點與數字角標，不清空未讀、不改變通知", @"switch", @"tabLabels.hideBadges", @"bell.slash"),
                DY778Row(@"底欄文字外觀", @"文字隱身仍可點擊，也可逐項改名", @"nav", @"tabLabels", @"textformat")]),
            DY778Section(@"系統播放資訊", @"關閉遮蔽後，按目前播放內容重新整理系統資訊。", @[
                DY778Row(@"遮蔽動態島播放資訊", @"隱藏抖音寫入系統的媒體資訊", @"switch", @"playback.hideNowPlaying", @"waveform.slash"),
                DY778Row(@"鎖定畫面資訊同步隱藏", @"動態島與鎖定畫面使用同一套系統媒體資訊，開啟後會同時隱藏。", @"warning", @"playback.nowPlayingScope", @"info.circle")])
        ];
    } else if ([self.page isEqualToString:@"tabLabels"]) {
        self.title=@"底欄文字外觀";
        NSMutableArray *items=[NSMutableArray new];
        id stored=[DY778Preferences() objectForKey:@"tabLabels.rules"];
        NSDictionary *rules=[stored isKindOfClass:NSDictionary.class] ? stored : @{};
        for (NSDictionary *item in DY778TabBarLabelItems()) {
            NSString *itemKey=item[@"key"];
            id rule=rules[itemKey]; if (![rule isKindOfClass:NSDictionary.class]) rule=@{};
            NSString *mode=rule[@"mode"],*description=DY778Bool(@"tabLabels.hideAll") ? @"跟隨整體 · 文字隱藏" : @"跟隨整體 · 原文字";
            if ([mode isEqual:@"native"]) description=@"保留原文字";
            else if ([mode isEqual:@"hidden"]) description=@"隱藏文字 · 區域仍可點擊";
            else if ([mode isEqual:@"custom"]) description=[@"自訂 · " stringByAppendingString:DY778TabBarLabelNormalizeTitle(rule[@"title"])];
            if (![item[@"present"] boolValue]) description=[description stringByAppendingString:@" · 此項目前未顯示"];
            NSMutableDictionary *row=[DY778Row(item[@"title"],description,@"tabLabel",itemKey,@"character.cursor.ibeam") mutableCopy];
            row[@"itemKey"]=itemKey; row[@"originalTitle"]=item[@"title"]; [items addObject:row];
        }
        if (!items.count) [items addObject:DY778Row(@"暫未識別到底欄文字",@"先返回首頁顯示底欄，再開啟本頁重新整理。",@"info",@"tabLabels.empty",@"info.circle")];
        self.sections=@[
            DY778Section(@"整體設定",@"預設關閉。只改變現有底欄文字的外觀，保留原區域的點擊、長按和跳轉。按實際欄目識別，底欄排序變化後仍使用對應設定。",@[
                DY778Row(@"啟用底欄文字外觀",@"隱藏或改名，不改變跳轉目的地",@"switch",@"tabLabels.enabled",@"textformat"),
                DY778Row(@"預設隱藏文字",@"開啟後未單獨設定的欄目文字透明",@"switch",@"tabLabels.hideAll",@"eye.slash")]),
            DY778Section(@"底欄角標", @"獨立開關，預設關閉，無需開啟文字外觀。隱藏底欄訊息等欄目的紅點、未讀數字及提示角標；只改變顯示，不標為已讀、不關閉系統通知。關閉後按抖音目前狀態恢復。", @[
                DY778Row(@"隱藏底欄紅點", @"保留底欄點擊、長按和未讀訊息狀態", @"switch", @"tabLabels.hideBadges", @"bell.slash")]),
            DY778Section(@"逐項設定",@"可跟隨整體、保留原文字、單獨隱藏或自訂名稱。支援文字與表情，最多12個字元；長名稱會縮小或省略。已被其他插件完全移除的按鈕無法恢復點擊；純圖示保持原樣。",items),
            DY778Section(@"恢復",@"關閉總開關即可恢復文字外觀，並保留已儲存的自訂設定。",@[
                DY778Row(@"重新整理底欄項目",@"重新讀取目前底欄",@"action",@"tabLabels.refresh",@"arrow.clockwise"),
                DY778Row(@"清空逐項設定",@"各欄目重新跟隨整體設定",@"action",@"tabLabels.reset",@"arrow.counterclockwise")])];
    } else if ([self.page isEqualToString:@"cache"]) {
        self.title = @"快取管理";
        self.sections = @[
            DY778Section(@"本機快取", @"清空應用快取、臨時檔案、頁面資源、投屏快取和日誌，僅保留識別到的插件配置。下拉重新整理用量。", @[
                DY778Row(@"快取用量", @"正在統計…", @"info", @"hostCacheUsage", @"internaldrive"),
                DY778Row(@"清理全部快取", @"清空快取目錄，保留插件配置", @"action", @"cleanHostCache", @"sparkles"),
                DY778Row(@"最近清理", @"尚未清理", @"info", @"lastCacheClean", @"clock.arrow.circlepath")]),
            DY778Section(@"開啟時清理", @"兩個開關獨立生效，每次觸發都會清空上述快取，頂部顯示本次清理量。與下方容量、時間規則無關。", @[
                DY778Row(@"啟動抖音時清理", @"抖音重新啟動後執行一次", @"switch", @"cache.onLaunch", @"power"),
                DY778Row(@"從背景返回時清理", @"從其他應用返回抖音後執行一次", @"switch", @"cache.onReturn", @"arrow.clockwise.circle")]),
            DY778Section(@"自動整理", @"上限針對上述目錄中的快取，插件配置不計入。超限時先清理最舊檔案；手動清空無需開啟此項。", @[
                DY778Row(@"按規則自動清理", @"按容量與時間整理，最舊檔案優先", @"switch", @"cache.enabled", @"arrow.triangle.2.circlepath"),
                DY778Row(@"可管理快取上限", @"單位 MB，0 表示不限制", @"number", @"cache.maxMB", @"internaldrive")]),
            DY778Section(@"檔案存放時間", @"時間與容量分別生效。「從不」只關閉按時間清理，容量超限仍會整理。使用抖音時新產生的快取會計入下一次檢查。", @[
                DY778Options(@"超過多久清理", @"cache.maxAgeHours", @[@"從不", @"1 天", @"1 週", @"1 個月（30 天）"], @[@0, @24, @168, @720]),
                DY778Row(@"自訂小時數", @"按檔案存放時間計算，0 表示從不", @"action", @"customCacheHours", @"clock.badge.checkmark")])
        ];
    } else if ([self.page isEqualToString:@"appearance"]) {
        self.title = @"外觀設定";
        self.sections = @[
            DY778Section(@"主題", @"跟隨抖音時，插件頁面會同步抖音的深淺色設定。獨立主題僅作用於 DY778 介面。", @[
                DY778Options(@"背景主題", @"appearance", @[@"跟隨抖音", @"淺色", @"深色"], @[@"system", @"light", @"dark"]),
                DY778Row(@"點綴色", @"按鈕、圖示與卡片的統一色彩", @"color", @"accent", @"paintpalette")])
        ];
    } else if ([self.page isEqualToString:@"liveAnalysisDisplay"]) {
        self.title = @"自訂顯示資料";
        NSMutableArray *sections = [NSMutableArray new];
        NSMutableArray *groups = [NSMutableArray new];
        NSMutableDictionary *rowsByGroup = [NSMutableDictionary new];
        for (NSDictionary *item in DY778LADisplayCatalog()) {
            NSString *group = item[@"group"] ?: @"顯示內容";
            if (!rowsByGroup[group]) { rowsByGroup[group] = [NSMutableArray new]; [groups addObject:group]; }
            [rowsByGroup[group] addObject:DY778Row(item[@"title"], item[@"detail"], @"switch", item[@"key"], item[@"icon"])];
        }
        for (NSString *group in groups) [sections addObject:DY778Section(group, @"預設全開，修改即時生效。關閉上級卡片時保留下級選擇；身份歸屬、權限及覆蓋範圍說明始終保留。", rowsByGroup[group])];
        self.sections = sections;
    } else if ([self.page isEqualToString:@"quickSettings.preferences"]) {
        self.title = @"快捷設定小窗";
        self.sections = @[
            DY778Section(@"喚起方式", @"兩種入口獨立生效。與快捷切號同時開啟時，長按「我」先選擇入口；VoiceOver 開啟時不佔用三指手勢。", @[
                DY778Row(@"長按底欄「我」", @"開啟插件小窗，相容快捷切換帳號", @"switch", DY778QuickSettingsLongPressKey, @"hand.tap"),
                DY778Row(@"三指雙擊介面", @"三根手指同時雙擊目前視窗", @"switch", DY778QuickSettingsThreeFingerKey, @"hand.draw")]),
            DY778Section(@"小窗外觀", @"拖動小窗頂部的短橫條可移動位置。開啟小窗後可邊調邊看。", @[
                DY778Range(@"小窗寬度", @"quickSettings.width", .72, 1, @"%"),
                DY778Range(@"小窗高度", @"quickSettings.height", .50, 1, @"%"),
                DY778Range(@"小窗不透明度", @"quickSettings.opacity", .35, 1, @"%"),
                DY778Row(@"恢復預設大小和位置", @"同時恢復不透明度", @"action", @"quickSettings.reset", @"arrow.uturn.backward")]),
            DY778Section(@"使用說明", @"小窗與完整設定共用同一套介面和偏好，修改即時生效。", @[
                DY778Row(@"分類與搜尋", @"小窗保留功能分類、搜尋、插件說明及更新日誌。", @"info", @"quickSettings.guide", @"magnifyingglass")])
        ];
    } else if ([self.page isEqualToString:@"toast.preferences"]) {
        self.title = @"Toast 提示中心";
        NSMutableArray *rows = [NSMutableArray new];
        NSDictionary *icons = @{@"playback":@"speedometer",@"feed":@"line.3.horizontal.decrease.circle",@"comments":@"text.bubble",@"messages":@"tray",@"account":@"person.crop.circle",@"backup":@"externaldrive",@"settings":@"gearshape",@"fansCheckin":@"calendar.badge.checkmark",@"livePoints":@"star.circle",@"liveAnalysis":@"chart.bar",@"radar":@"person.crop.circle.badge.checkmark"};
        for (NSDictionary *category in DY778ToastCategories()) {
            NSMutableDictionary *row = [DY778Row(category[@"title"], category[@"detail"], @"switch", category[@"key"], icons[category[@"id"]] ?: @"bell") mutableCopy];
            row[@"searchTerms"] = [category[@"channels"] componentsJoinedByString:@" "];
            [rows addObject:row];
        }
        self.sections = @[
            DY778Section(@"總開關", @"關閉總開關不清除下方選擇，重新開啟時恢復原有提示設定。", @[
                DY778Row(@"顯示 Toast 提示", @"統一控制 DY778 提示，不關閉實際功能", @"switch", DY778ToastEnabledKey, @"text.bubble")]),
            DY778Section(@"按功能顯示", @"所有分類預設開啟，修改即時生效。只隱藏提示及其震動／播報，不取消業務、系統通知或確認彈窗；提示內的停止按鈕也會隱藏，請從原功能頁停止任務。", rows)
        ];
    } else if ([self.page isEqualToString:@"changelog"]) {
        self.title = @"更新日誌";
        self.sections = @[
            DY778Section(@"1.1-7 · 更新", @"相較 1.1-6", @[
                DY778Row(@"福袋助手", @"修復僅評論時對附帶狀態行和報名按鈕的識別，等待傳送成功後繼續報名。", @"info", @"changes.117.lucky", @"gift"),
                DY778Row(@"紅包助手", @"同帳號同場直播最多自動嘗試一次 1 鑽參與，後續明確免費才繼續。", @"info", @"changes.117.ticket", @"diamond"),
                DY778Row(@"未中獎自動關閉", @"普通和超級福袋支援「沒抽中福袋」等結果。優先點「知道了」，中獎、待開獎和付款彈窗保留。各助手獨立設定，預設關閉。", @"info", @"changes.117.miss", @"xmark.circle"),
                DY778Row(@"草稿與拍攝配樂", @"選曲、草稿、錄製和編輯時保留原生音訊及音樂時長。", @"info", @"changes.117.draft", @"music.note"),
                DY778Row(@"聲音增強與共播", @"相容聲音比畫面先啟動的情況。可查看輸出啟動次數、音訊回呼和累計增強幀數。拍攝、編輯和草稿保留原聲。", @"info", @"changes.117.audio", @"speaker.wave.2"),
                DY778Row(@"評論可見性檢測", @"發布評論或回覆 8 秒後檢查本次查詢的首屏列表，結果僅供參考。", @"info", @"changes.117.visibility", @"eye"),
                DY778Row(@"直播資料", @"恢復主播資料、人氣榜、前 9 貢獻榜、本地禮物榜和禮物明細，可自訂顯示項目。", @"info", @"changes.117.analysis", @"chart.bar.xaxis"),
                DY778Row(@"精準 PK 進度條", @"同時開啟直播資料分析和 PK 進度條，顯示雙方分數和差值。", @"info", @"changes.117.pk", @"chart.bar.fill"),
                DY778Row(@"撤回訊息定位", @"按會話和訊息編號查詢原訊息，居中並短暫高亮。", @"info", @"changes.117.locate", @"bubble.left"),
                DY778Row(@"iOS 14", @"調整音訊框架連結，相容早期系統的載入路徑。", @"info", @"changes.117.ios", @"iphone")]),
            DY778Section(@"1.1-6 · 修復", @"相較 1.1-5", @[
                DY778Row(@"評論可見性檢測（測試）", @"修復抖音 41.4.0 開啟檢測後發布評論可能閃退的問題。正文被隱藏時單獨說明本次列表的檢測結果。", @"info", @"changes.116.visibility", @"bubble.left"),
                DY778Row(@"連線主播人數", @"適配 41.4.0 雙人、多人 PK 和媒體連線。人數跟隨各自畫面，避開 PK 條和官方禮物膠囊，同角時優先排在禮物下方。彈窗可蓋住人數，切房、換位或下線後清除舊顯示。", @"info", @"changes.116.seats", @"person.2.fill"),
                DY778Row(@"粉絲團自動簽到", @"適配 41.4.0 的主播名單、簽到日期、免費資格和已簽狀態，相容新版簽到結果，減少漏簽和重複提交。", @"info", @"changes.116.fansCheckin", @"checkmark.circle"),
                DY778Row(@"星牌查詢", @"適配 41.4.0 主頁導覽列及吸頂切換，修復入口缺失或重複的問題。取消啟動時的主播預熱搜尋，自動任務不再搜尋抖音號。", @"info", @"changes.116.starQuery", @"star.circle.fill"),
                DY778Row(@"推薦頁直播預覽", @"修復部分 PK、多人連線和組合畫面被當成單主播影片拉伸的問題，保留原生預覽佈局。", @"info", @"changes.116.preview", @"rectangle.on.rectangle")]),
            DY778Section(@"1.1-6 · 最佳化", @"", @[
                DY778Row(@"快捷設定小窗", @"二級及更深頁面可從列表中部、普通按鈕或只讀說明上右滑。返回時畫面跟手移動，短滑可回彈，點返回也有過渡。減少連續返回失靈、滾動衝突和底部遮擋。寬高、位置和不透明度可調。", @"info", @"changes.116.quick", @"rectangle.inset.filled"),
                DY778Row(@"直播間滾動", @"減少滑動列表時開播時長、懸浮入口和快捷小窗的重複佈局，保留切房、轉屏與定時重新整理。", @"info", @"changes.116.liveLayout", @"waveform.path.ecg"),
                DY778Row(@"日常作品解析", @"日常作品改為先顯示解析卡片，確認後再儲存。按本機已有資料展示作者、文案、媒體和統計，發布時間可精確到秒，缺失時不推算。普通和日常作品都可點卡片外或右上角的 × 關閉。", @"info", @"changes.116.daily", @"square.and.arrow.down")]),
            DY778Section(@"1.1-6 · 新增", @"", @[
                DY778Row(@"直播自動領積分", @"開啟後，進入直播間即可自動領取已解鎖的積分。相容從 0 開始編號的八檔狀態，逐檔核對領取回執，全部領完後當天停止。", @"info", @"changes.116.points", @"star.circle"),
                DY778Row(@"福袋助手 · 額外參與條件", @"可分別允許關注主播、花 1 鑽加入粉絲團，預設均關閉。支援與口令評論組合，已完成的步驟不會重複提交。修復多頁面時找不到參與容器的問題，入團後重新核對資格再報名。", @"info", @"changes.116.lucky", @"gift"),
                DY778Row(@"紅包助手 · 1 鑽參與和提醒", @"獨立開關「參與需 1 鑽的紅包」預設關閉。相容分行標價和人氣票紅包，修正重新開啟後仍提示付費跳過的問題。已參與但未確認扣費時提示需 1 鑽，收到同一紅包的消費回執才提示已花費 1 鑽石。", @"info", @"changes.116.redEnvelope", @"diamond"),
                DY778Row(@"直播自動任務時機", @"福袋、超級福袋、紅包和自動領積分可獨立選擇立即執行、倒數計時執行或入場延時，預設立即執行。活動按各自剩餘時間判斷，積分以北京時間當日結束為準。", @"info", @"changes.116.timing", @"timer"),
                DY778Row(@"開播時長收納", @"新增「收納開播時長」開關，預設關閉。開啟「合併懸浮入口」後仍保留獨立膠囊，可自行收納到直播工具。收納後按秒更新，點按可查看時長。「懸浮入口 → 入口外觀」支援自訂圖示、大小、隱藏文字和透明背景。", @"info", @"changes.116.clockEntry", @"clock.fill"),
                DY778Row(@"精準 PK 進度條", @"己方在左、對方在右，差值跟隨紅藍交界。支援雙人 PK 和多人團戰，比分使用等寬數字，減少數值變化時的跳動。膠囊大小、底色、不透明度及數字字號、顏色可調。", @"info", @"changes.116.livePK", @"chart.bar.fill"),
                DY778Row(@"本地禮物榜", @"可切換原榜、前 9 貢獻榜和本地榜，支援設定預設榜。僅統計本機入場並開啟記錄後收到的禮物。沿用前 9 貢獻榜的排名、頭像和暱稱樣式，顯示禮物種數與鑽石合計。點按送禮人查看禮物、數量和對應送禮值，返回時保留列表位置。", @"info", @"changes.116.localGiftRank", @"gift.fill"),
                DY778Row(@"直播定時彈幕", @"支援單條重複、順序循環和隨機傳送。順序模式從所選條目開始，多條隨機時避免連續傳送同一條。可在設定和直播間編輯頁選擇模式。", @"info", @"changes.116.barrage", @"clock"),
                DY778Row(@"作品解析 · 互動統計", @"增加點讚、評論、收藏、分享、下載和推薦六項統計，預設全開。可在「自訂顯示內容」逐項關閉。每行兩項，缺失或隱藏時自動補位，保留零值和單項複製。", @"info", @"changes.116.shareStats", @"square.grid.2x2"),
                DY778Row(@"背景音訊共播", @"在「影片播放 → 背景播放」開啟後，正在播放的影片或非互動直播切到背景或子母畫面時，可嘗試和其他應用同時發聲。預設關閉。", @"info", @"changes.116.mix", @"speaker.wave.2"),
                DY778Row(@"AI 評論 · 模型與餘額", @"中轉站支援重新整理、搜尋和選擇可用模型，也可手填模型 ID。入口顯示目前模型，可查詢餘額和用量。思考等級預設跟隨模型，支援時可選低、中、高。", @"info", @"changes.116.relay", @"cpu"),
                DY778Row(@"AI 評論 · 人設", @"提供自然隨和、幽默接梗、細節觀察等 12 種預設，也可編輯自訂人設。", @"info", @"changes.116.persona", @"person"),
                DY778Row(@"AI 評論 · 收起後繼續分析", @"抖音保持前景時，收起鍵盤或評論區仍可繼續分析。回到同一作品點 AI 查看結果，可複製或手動確認發布。", @"info", @"changes.116.analysis", @"text.bubble"),
                DY778Row(@"評論鍵盤工具列", @"支援拖動排序、移除、加回按鈕和恢復預設排列。按鈕間距適應可用寬度及傳送按鈕變化。關閉 AI 評論後仍可調整原生按鈕。", @"info", @"changes.116.toolbar", @"slider.horizontal.3")]),
            DY778Section(@"1.1-5 更新：", @"", @[
                DY778Row(@"粉絲團免費簽到", @"識別當月簽到數為零的日曆。已簽到的主播自動跳過，日曆資料不完整時保留待核對。", @"info", @"changes.115.fansCalendar", @"calendar"),
                DY778Row(@"快捷小窗逐級返回", @"在影片播放等子選單點左上角返回或向右滑動可回到上一級。短滑取消後可繼續操作，回到首頁後再返回即關閉小窗。", @"info", @"changes.115.quickBack", @"chevron.backward"),
                DY778Row(@"推薦頻道與底欄", @"可在「影片播放」關閉下拉重新整理推薦頻道。底欄文字設為透明後，從冷啟動第一幀應用。", @"info", @"changes.115.feedAppearance", @"arrow.down"),
                DY778Row(@"燈牌續燈", @"等待關注狀態和當日任務就緒再檢查續燈。預設關閉，開啟後每位符合條件的主播每天自動消費 1 鑽。", @"info", @"changes.115.lampRenewal", @"star"),
                DY778Row(@"自訂圖示備份", @"備份與還原包含評論排序及直播懸浮入口選用的圖片。", @"info", @"changes.115.iconBackup", @"square.and.arrow.down"),
                DY778Row(@"連線人數四角定位", @"支援精準或模糊人數、純數字和四角定位。重新整理間隔預設 5 秒，房內修改即時生效。", @"info", @"changes.115.seatCorners", @"person.2.fill"),
                DY778Row(@"播放模式互斥", @"修正連播完成判斷，自動播放與播完自動暫停切換前彈窗確認。舊雙開配置保留自動播放。", @"info", @"changes.115.playbackConflict", @"play.circle"),
                DY778Row(@"入口隱藏文字", @"直播懸浮入口可調整大小和文字，支援透明 PNG、GIF 與 APNG。", @"info", @"changes.115.entryText", @"textformat"),
                DY778Row(@"線上觀眾貢獻榜", @"展示能確認的送禮值，缺少精確資料時保留等待提示。", @"info", @"changes.115.rank", @"list.number"),
                DY778Row(@"日常作品直存", @"分享欄解析按鈕識別日常後直接儲存模型中的資源，完成時顯示打鉤提示和震動。", @"info", @"changes.115.dailySave", @"square.and.arrow.down"),
                DY778Row(@"直播與首頁", @"新增連線主播人數、首頁重按保留作品和保持單列；調整直播卡片進房時的畫面交接。", @"info", @"changes.115.seatAndHome", @"rectangle.on.rectangle"),
                DY778Row(@"設定介面統一", @"快捷小窗與提示中心共用 DY778 卡片和搜尋，修正轉場幾何衝突；提示中心保持獨立入口。", @"info", @"changes.115.unifiedUI", @"rectangle.inset.filled"),
                DY778Row(@"多人 PK 預設摺疊", @"按主播展開貢獻列表，主播標題保持置頂，可再次點擊收起。", @"info", @"changes.115.pkGroups", @"list.bullet.indent"),
                DY778Row(@"主播資料卡片", @"目前主播與百強卡片保留七項指標，粉絲團人數獨佔一行。", @"info", @"changes.115.metrics", @"chart.bar"),
                DY778Row(@"自訂顯示資料", @"在直播資料設定逐項選擇顯示內容，預設全開、即時生效，不關閉業務或隱藏安全說明。", @"info", @"changes.115.display", @"checklist"),
                DY778Row(@"播放比例總開關", @"可統一關閉縮放並恢復原比例，保留右側欄、暱稱和文案各自設定。", @"info", @"changes.115.scale", @"arrow.up.left.and.arrow.down.right"),
                DY778Row(@"主頁影片佈局", @"改善主頁點開作品後的畫面縮小、留白與舊視圖複用問題。", @"info", @"changes.115.layout", @"play.rectangle"),
                DY778Row(@"主頁與搜尋返回穩定性", @"移除佈局中的懶載入路由讀取，增加重入和轉場保護；複雜真機場景仍需複測。", @"info", @"changes.115.stability", @"checkmark.shield"),
                DY778Row(@"評論排序外觀", @"改善滾動及查看大圖返回時的排序圖示閃爍，支援透明或動態圖示。", @"info", @"changes.115.sort", @"arrow.up.arrow.down"),
                DY778Row(@"全螢幕播放", @"調整轉場和根視圖恢復時機，避免修改無關頁面及錯位疊加。", @"info", @"changes.115.fullscreen", @"arrow.up.left.and.arrow.down.right"),
                DY778Row(@"廣告章節", @"修正虛擬首章導致的廣告索引錯位；無法確認章節結構時不自動跳轉。", @"info", @"changes.115.ads", @"forward.end"),
                DY778Row(@"編輯與錄音隔離", @"聲音增強不接管編輯、錄音和通話音訊；不改變宿主音訊會話與路由。", @"info", @"changes.115.editing", @"waveform"),
                DY778Row(@"長評論可見性", @"用「」標出對應評論；超過五個字元顯示開頭和省略號，再標註本次列表的結果。", @"info", @"changes.115.visibility", @"eye"),
                DY778Row(@"粉絲團簽到", @"支援按主播選擇、設定每日時間和一鍵補簽，按目前帳號儲存簽到結果。", @"info", @"changes.115.fansCheckin", @"calendar.badge.checkmark"),
                DY778Row(@"聲音增強", @"僅處理已確認前景播放的獨佔輸出；通話、中斷、錄音、編輯和未知後端自動旁路。", @"info", @"changes.115.audio", @"speaker.wave.2"),
                DY778Row(@"直播卡片身份入口", @"支援四種配色和透明背景；雙指雙擊卡片空白處快速顯示或隱藏外顯入口。", @"info", @"changes.115.liveCard", @"paintpalette"),
                DY778Row(@"特別關注", @"修復冷啟動依賴設定頁的問題，完善帳號就緒、前景排程與超時恢復。", @"info", @"changes.115.radar", @"bell.badge"),
                DY778Row(@"快捷設定小窗", @"長按「我」或三指雙擊開啟；支援搜尋、分類、即時設定與帳號切換入口選擇。", @"info", @"changes.115.quickSettings", @"slider.horizontal.3"),
                DY778Row(@"隱私上傳保護", @"補齊任務啟動層與日常上報路徑，兩項保護獨立生效，不攔截點讚評論等無關請求。", @"info", @"changes.115.privacy", @"hand.raised"),
                DY778Row(@"權限內原生下載", @"優先使用目前作品已獲權限的原生清晰度與鏡像地址；受限作品不交給外部解析。", @"info", @"changes.115.download", @"square.and.arrow.down"),
                DY778Row(@"免費評論福袋", @"收斂已確認參與的本輪評論面板；失敗和超時不重複提交，不干擾使用者手動編輯。", @"info", @"changes.115.lucky", @"gift"),
                DY778Row(@"Toast 管理", @"增加總開關與分功能開關，預設全部開啟；關閉提示不停止業務或破壞完成回呼。", @"info", @"changes.115.toast", @"text.bubble"),
            ]),
            DY778Section(@"1.1-4 更新：", @"", @[
                DY778Row(@"分享欄與頭像", @"改善分享欄解析按鈕顯示，支援儲存作者原圖及尺寸提示。", @"info", @"changes.114.share", @"sparkles"),
                DY778Row(@"遊客關注限制", @"遊客及身份切換期間暫停關注操作，切回帳號後重新整理關注和會員資料。", @"info", @"changes.114.identity", @"person.crop.circle"),
                DY778Row(@"上下半屏左滑", @"上下半屏可分別選擇左滑切換頻道或進入作者主頁。", @"info", @"changes.114.gesture", @"hand.draw"),
                DY778Row(@"藍字與附件共發", @"藍字可與圖片、表情包及語音一起發布，改善交替樣式。", @"info", @"changes.114.comment", @"textformat"),
                DY778Row(@"貢獻榜進入主頁", @"點擊前九貢獻榜使用者可開啟主頁，並正常返回直播。", @"info", @"changes.114.audience", @"person.crop.circle"),
                DY778Row(@"超級福袋參與與面板", @"開啟面板時保留目前活動和參與結果，完善免費購物粉絲團任務的參與銜接。", @"info", @"changes.114.capture", @"waveform.path.ecg"),
                DY778Row(@"刷影片效能最佳化", @"減少刷影片、全螢幕佈局和圖片處理中的重複工作。", @"info", @"changes.114.performance", @"speedometer"),
                DY778Row(@"星牌查詢排版", @"恢復消費等級鑽石上下限、數字千位分組與多行排版。", @"info", @"changes.114.stars", @"diamond"),
                DY778Row(@"聲音增強自訂", @"增加30%至300%自訂增強；高檔位可能改變音色。", @"info", @"changes.114.audio", @"waveform"),
                DY778Row(@"評論可見性檢測", @"發布成功 8 秒後檢測，背景取消且返回時不補彈提示；結果僅供參考。", @"info", @"changes.114.visibility", @"eye"),
                DY778Row(@"解析滑條與底欄文字", @"解析彈窗滑條可連續調整，底欄文字支援隱藏和自訂。", @"info", @"changes.114.tabs", @"textformat"),
                DY778Row(@"直播粉絲團資料", @"目前主播及百強榜顯示粉絲團人數，未取得資料時明確提示。", @"info", @"changes.114.club", @"star.circle"),
                DY778Row(@"福袋參與與提醒", @"改善報名銜接；已在對應直播間時，不再彈出開獎前提醒。", @"info", @"changes.114.lucky", @"gift"),
                DY778Row(@"燈牌助手", @"預設關閉；開啟後為已關注且燈牌點亮的主播自動消費 1 鑽續燈，確認完成後提示。", @"info", @"changes.114.lamp", @"star.circle"),
                DY778Row(@"自動播放", @"完善播放結束後的連播，避免重複切換和圖集背景音樂引發誤切換。", @"info", @"changes.114.autoplay", @"forward.end"),
                DY778Row(@"阻止上傳瀏覽記錄", @"可關閉作品瀏覽記錄上傳，包含影片、圖文和日常。", @"info", @"changes.114.viewHistory", @"eye.slash"),
                DY778Row(@"播放介面比例", @"右側欄、暱稱、文案支援獨立縮放。", @"info", @"changes.114.playbackScale", @"arrow.up.left.and.arrow.down.right"),
                DY778Row(@"低讚作品過濾", @"按自訂點讚門檻過濾後續推薦作品。", @"info", @"changes.114.lowLikes", @"line.3.horizontal.decrease.circle"),
                DY778Row(@"分享防誤建群", @"多選私信分享時隱藏建群傳送，保留分別傳送。", @"info", @"changes.114.quietShare", @"square.and.arrow.up"),
                DY778Row(@"新群自動免打擾", @"可為啟用後新加入的群設定免打擾，手動設定優先。", @"info", @"changes.114.newGroup", @"bell.slash"),
                DY778Row(@"底欄紅點", @"可獨立隱藏底欄紅點和未讀角標。", @"info", @"changes.114.badges", @"circle"),
                DY778Row(@"直播自動點讚提速", @"預設間隔0.3秒，每20次休息1秒；保留已設定的節奏。", @"info", @"changes.114.like", @"hand.thumbsup")]),
            DY778Section(@"1.1-3 更新：", @"", @[
                DY778Row(@"直播卡片與全螢幕", @"人數、時長和身份入口分別拖動、固定並記住位置；調整暱稱與標題的間距，改善全螢幕首幀、底欄銜接及圖文實況顯示。", @"info", @"changes.113.livecard", @"play.rectangle"),
                DY778Row(@"懸浮入口", @"各入口可獨立調整閒置不透明度；貼邊後在切房、查看主頁或返回前景時保持位置，點按或拖動後展開。", @"info", @"changes.113.dock", @"rectangle.leadinghalf.inset.filled"),
                DY778Row(@"消費等級與樣式預覽", @"主頁取得消費等級後穩定顯示，查詢頁複用已有資料；等級膠囊支援全螢幕預覽、儲存，以及左上角和右劃返回。", @"info", @"changes.113.level", @"diamond"),
                DY778Row(@"特別關注", @"支援抖音號、使用者 UID 和主頁分享連結查詢，核對頭像暱稱後新增；不同帳號分別儲存關注對象與記錄。", @"info", @"changes.113.radar", @"person.crop.circle.badge.checkmark"),
                DY778Row(@"直播資料彈窗", @"調整深淺色、預覽背景和遮罩，大小、圓角、不透明度及拖動設定更協調。", @"info", @"changes.113.analysis", @"slider.horizontal.3"),
                DY778Row(@"直播身份切換", @"切回帳號後重新整理左上角的主播關注關係、燈牌和會員資訊；完善遊客請求與點讚限制，防止舊身份資料覆蓋目前顯示。", @"info", @"changes.113.identity", @"arrow.triangle.2.circlepath"),
                DY778Row(@"紅包參與", @"處理等待結束後未及時收起的情況，避免影響後續紅包；切房或退出時及時結束目前任務。", @"info", @"changes.113.redEnvelope", @"dy778.redEnvelope"),
                DY778Row(@"聊天時間標籤", @"僅為真實訊息顯示時間，排除系統提示與商家評價；長文本、影片回覆和分享卡片在空間不足時單獨預留一行。", @"info", @"changes.113.messageTime", @"text.bubble"),
                DY778Row(@"分享按鈕管理", @"作品解析 → 配置分享欄按鈕：按名稱顯示或隱藏分享按鈕，支援合拍、舉報與自訂名稱。長按拖動排序，開啟「顯示解析按鈕」後可一併排列「解析作品」，立即生效。", @"info", @"changes.113.shareMenu", @"text.alignleft"),
                DY778Row(@"作品解析與下載", @"作品解析 → 顯示解析按鈕：展示作者頭像暱稱、作品文案、發布時間、IP 屬地、原畫和背景音樂。三種彈窗樣式支援深淺色與尺寸自適應，點按膠囊複製連結，點擊按鈕下載。影片、圖片和實況支援單項或批次儲存到相簿；音樂以 .mp3 命名並開啟系統儲存介面。開始下載後自動收起彈窗，可繼續瀏覽影片；下載顯示進度，儲存成功後打鉤並輕震動。", @"info", @"changes.113.shareParser", @"sparkles"),
                DY778Row(@"主播庫與查詢記錄", @"直播 → 星牌查詢 → 主播庫：支援搜尋、啟停和批次新增抖音號、使用者 UID 或主頁連結。查詢可停止後繼續，關閉查詢頁後仍可執行；結果按帳號儲存並記錄北京時間，重新開啟可查看歷史。抖音進入背景後暫停，回到前景自動續查，手動停止的任務需手動繼續。", @"info", @"changes.113.fans", @"person.crop.rectangle.stack"),
                DY778Row(@"觀眾列表選項", @"直播 → 直播資料 → 觀眾列表預設榜單：可選貢獻榜優先或原榜優先，下次開啟時生效；前九貢獻榜的可識別使用者支援點按進入主頁。", @"info", @"changes.113.audience", @"person.3.fill"),
                DY778Row(@"預設藍字", @"影片與互動 → 評論設定 → 發布樣式：選擇「預設藍字」後無需輸入符號，支援六種標識與八種排列，可預覽後發布評論或回覆。", @"info", @"changes.113.commentPreset", @"textformat"),
                DY778Row(@"分區橫滑", @"影片與互動 → 影片播放 → 分區橫滑：上半屏左右滑切換頻道，下半屏左滑進入作者主頁；最右側頻道、圖文翻頁和控制項保留原有操作。", @"info", @"changes.113.splitSwipe", @"hand.draw"),
                DY778Row(@"獨立底欄背景", @"影片與互動 → 影片播放 → 底欄背景：可選預設、透明或磨砂，適配影片、圖文實況和朋友日常，切換頁面時匹配對應佈局。", @"info", @"changes.113.tabBar", @"rectangle.bottomthird.inset.filled"),
                DY778Row(@"聲音增強", @"影片與互動 → 影片播放 → 聲音增強：支援 +50% 至 +300% 的聲音增益，切換檔位或關閉即時生效，保留靜音。", @"info", @"changes.113.audio", @"speaker.wave.3"),
                DY778Row(@"文案標籤點擊控制", @"影片與互動 → 影片播放 → 文案標籤：可禁止標籤跳轉搜尋，保留標籤文字、@使用者及文案展開。", @"info", @"changes.113.caption", @"text.badge.minus"),
                DY778Row(@"放大瀏覽鎖定", @"影片與互動 → 影片播放 → 放大瀏覽時鎖定作品：雙指放大後禁止上下滑切換作品，仍可縮放和拖動畫面，退出放大後恢復。", @"info", @"changes.113.pinch", @"lock.rectangle"),
                DY778Row(@"廣告章節跳過", @"影片與互動 → 影片播放 → 自動跳過廣告章節：跳過影片中已標記的廣告片段，保持播放並同步彈幕，完成後顯示數量與成功回饋。", @"info", @"changes.113.chapters", @"forward.end"),
                DY778Row(@"主頁預設標籤", @"影片與互動 → 主頁與隱私 → 進入主頁預設進入作品頁：開啟主頁時優先顯示作品，仍可手動切換其他標籤。", @"info", @"changes.113.profile", @"square.grid.2x2"),
                DY778Row(@"訪客記錄控制", @"影片與互動 → 主頁與隱私 → 禁止上傳訪客記錄：阻止本機新發起的主頁訪問記錄上傳，不刪除已有記錄。", @"info", @"changes.113.privacy", @"eye.slash"),
                DY778Row(@"快捷切換帳號", @"長按底欄「我」開啟帳號列表，改善列表尺寸與切換動畫。", @"info", @"changes.113.account", @"person.crop.circle")]),
            DY778Section(@"1.1-2 更新：", @"", @[
                DY778Row(@"評論排序", @"評論可按點讚、回覆、時間或圖片實況排序，入口跟隨評論面板顯示。", @"info", @"changes.112.sort", @"line.3.horizontal.decrease"),
                DY778Row(@"延長影片拍攝", @"普通影片支援延長拍攝，關閉或切換模式後恢復原有限制。", @"info", @"changes.112.record", @"video.badge.plus"),
                DY778Row(@"自動播放", @"推薦、搜尋開啟的作品和個人主頁作品可分別連播；直播卡片停留時間可設為 3–15 秒。總開關及三個頁面範圍均預設關閉。", @"info", @"changes.112.autoplay", @"forward.end"),
                DY778Row(@"看過作品篩選", @"可在首頁後續推薦中過濾本機已記錄的作品，記錄按帳號分開儲存，並支援清空。", @"info", @"changes.112.seen", @"eye.slash"),
                DY778Row(@"主頁消費等級", @"主頁可顯示消費等級，支援樣式調整，改善重新整理與對齊。", @"info", @"changes.112.fans", @"diamond"),
                DY778Row(@"直播卡片身份入口", @"遊客與帳號選擇入口獨立開關，預設關閉。從卡片進入使用卡片選擇；普通進入與上下滑換房使用預設身份規則。", @"info", @"changes.112.identityEntry", @"person.crop.circle.badge.checkmark"),
                DY778Row(@"本場新增粉絲", @"目前主播和人氣榜百強主播均可顯示介面返回的本場新增關注，缺失或請求失敗時明確提示，不以零代替未知。", @"info", @"changes.112.followers", @"person.badge.plus"),
                DY778Row(@"評論藍字樣式", @"支援六種藍字樣式、自訂符號和混合預覽，改善短文字與回覆的顯示穩定性。", @"info", @"changes.112.blue", @"paintpalette"),
                DY778Row(@"DYstorage 共存", @"同時注入 DYstorage 時將設定入口交由其收納，相容入口新增順序並避免重複；未注入或介面不可用時保留原有入口。", @"info", @"changes.112.storage", @"square.stack"),
                DY778Row(@"啟動模組與全螢幕", @"沿用前景分批安裝，合併重複佈局；全螢幕適配結果按應用版本快取在本機，背景分片安裝，減少重複查詢與重新整理。", @"info", @"changes.112.startup", @"bolt"),
                DY778Row(@"全螢幕畫面與底欄", @"最佳化作品首幀、個人主頁作品、直播預覽及底部控制項銜接，處理畫面錯位和底部黑線；搜尋預覽與小窗保持對應佈局。", @"info", @"changes.112.fullscreen", @"arrow.up.left.and.arrow.down.right"),
                DY778Row(@"推薦歷史存取", @"看過記錄在背景讀取和合併儲存，推薦回呼使用記憶體快照；未準備好或整頁均被過濾時保留原頁，避免反覆補頁。", @"info", @"changes.112.seenStorage", @"internaldrive"),
                DY778Row(@"直播卡片與入口", @"調整人數、時長膠囊的預設位置、橫豎屏佈局與點擊區域，完善身份膠囊、入口避讓和位置保持。", @"info", @"changes.112.livecard", @"clock"),
                DY778Row(@"紅包與福袋回饋", @"按目前房間和帳號核對任務結果，紅包確認進入等待或結果狀態後再計入已搶數量；多個助手的提示依次顯示。", @"info", @"changes.112.helpers", @"gift"),
                DY778Row(@"超級福袋任務", @"完善觀看等待、同房多活動及明確免費入團任務，核對本場原生按鈕與參與回執；參與條件和可能附帶關注以紅字提醒。", @"info", @"changes.112.superLucky", @"gift.circle"),
                DY778Row(@"提醒與彈窗", @"特別關注提醒延後到介面穩定時顯示；調整操作確認的緊湊佈局、深淺色和大字號顯示，內容變化時取消過期操作。", @"info", @"changes.112.notice", @"bell.badge"),
                DY778Row(@"設定說明與預設值", @"新增功能預設關閉，已儲存的選擇繼續保留。測試功能說明更清晰，排序範圍、拍攝限制和資料缺失等重點使用紅字。", @"info", @"changes.112.settings", @"slider.horizontal.3"),
                DY778Row(@"直播身份保持", @"修復切背景、下拉狀態列、查看主頁、回覆私信和小窗造成身份變化；目前房間沿用進入時身份，手動切換或真正換房後再確定身份。", @"info", @"changes.112.identity", @"person.crop.circle"),
                DY778Row(@"身份與助手聯動", @"修復開啟隱身進入後帳號房間也停用助手的問題；帳號身份繼續執行已開啟的紅包、福袋、超級福袋和定時彈幕，遊客及切換中暫停，開關保留。", @"info", @"changes.112.automation", @"checkmark.circle"),
                DY778Row(@"直播資料面板", @"修復榜單請求未啟動、重新整理無回應和關閉按鈕無效的路徑；人氣榜百強與主播詳情獨立展示，關閉時取消過期任務。", @"info", @"changes.112.panel", @"chart.bar.xaxis")]),
            DY778Section(@"1.1-1 更新：", @"", @[
                DY778Row(@"自動點讚隔離", @"阻止插件自動任務互相觸發，手動點讚保留原行為。", @"info", @"changes.9.like", @"hand.thumbsup"),
                DY778Row(@"影片播放增強", @"禁止倒數計時自動進房，全螢幕覆蓋正常刷作品，並可隱藏系統播放資訊。", @"info", @"changes.9.playback", @"play.rectangle"),
                DY778Row(@"直播資料視窗", @"縮小直播資料面板，並壓縮內部文字與膠囊。", @"info", @"changes.9.analysis", @"chart.bar.xaxis"),
                DY778Row(@"設定分類整理", @"首頁入口按名稱字數排列，直播定時彈幕移至直播分組末尾。", @"info", @"changes.9.settings", @"slider.horizontal.3"),
                DY778Row(@"評論藍字樣式", @"可自訂符號並預覽標記區間，未取得有效話題編號時保留原文。", @"info", @"changes.9.comments", @"paintpalette"),
                DY778Row(@"直播懸浮收納", @"支援合併入口、左右貼邊與停靠透明度，直播時長可單獨設定樣式。", @"info", @"changes.9.dock", @"square.stack"),
                DY778Row(@"聊天時間標籤", @"系統通知和商家評分卡使用原有佈局。", @"info", @"changes.9.time", @"clock")]),
            DY778Section(@"1.0-8 更新：", @"", @[
                DY778Row(@"直播資料分析", @"百強人氣標明精度。點 PK 查看雙方貢獻，點觀眾查看已記錄禮物。", @"info", @"changes.8.analysis", @"chart.bar.xaxis"),
                DY778Row(@"聊天時間標籤", @"收到的訊息在氣泡右側顯示時間，自己傳送的在左側。回覆影片時跟隨回覆文字。", @"info", @"changes.8.time", @"clock"),
                DY778Row(@"完整備份與還原", @"支援系統檔案匯出 ZIP、帳號歸屬保留、特別關心及訊息記錄還原、二次確認清空。非互關次數不受影響。", @"info", @"changes.8.backup", @"externaldrive")]),
            DY778Section(@"1.0-7 更新：", @"", @[
                DY778Row(@"搜尋與開獎提醒", @"新增首頁功能搜尋及開獎前15秒提醒，支援直接調整設定、查看主播和返回直播間。", @"info", @"changes.7.searchReminder", @"magnifyingglass"),
                DY778Row(@"星牌與附帶關注", @"改善燈牌資料複核，補充助手任務後非同步關注的攔截。", @"info", @"changes.7.fansFollow", @"star.circle"),
                DY778Row(@"收藏與關注清理", @"新增分類多選、未分類清理、關注篩選與排除，改善中斷恢復和處理節奏。", @"info", @"changes.7.cleanup", @"rectangle.stack.badge.minus"),
                DY778Row(@"直播助手", @"修復福袋多條件參與，完善點讚與連擊特效遮蔽。", @"info", @"changes.7.live", @"gift")]),
            DY778Section(@"1.0-6 更新：", @"", @[
                DY778Row(@"超級福袋與紅包助手", @"新增自動參與與懸浮狀態；完善觀看任務、多活動及團購福袋識別。", @"info", @"changes.6.helpers", @"gift"),
                DY778Row(@"直播體驗", @"完善 41.0 點讚適配，修復點讚特效遮蔽，最佳化狀態提示與膠囊銜接。", @"info", @"changes.6.live", @"hand.thumbsup"),
                DY778Row(@"使用須知與說明", @"新增首次進入設定時的閱讀確認，補充使用提醒與版本更新日誌。", @"info", @"changes.6.notice", @"doc.text")]),
            DY778Section(@"1.0-5 更新：", @"", @[
                DY778Row(@"直播卡片與常用工具", @"完善卡片樣式預覽、拖動定位、遊客觀看及定時彈幕設定。", @"info", @"changes.5.tools", @"rectangle.on.rectangle"),
                DY778Row(@"相容性與提示", @"最佳化福袋提醒，完善 41.0 列表清理與播放暫停適配。", @"info", @"changes.5.compatibility", @"checkmark.circle")]),
            DY778Section(@"1.0-4 更新：", @"", @[
                DY778Row(@"直播工具", @"新增遊客直播與定時彈幕常用設定，最佳化直播卡片定位和操作回饋。", @"info", @"changes.4", @"play.rectangle")]),
            DY778Section(@"1.0-3 更新：", @"", @[
                DY778Row(@"主頁與互動增強", @"新增主頁數字自訂、特別關注、星牌查詢與互動二次確認，完善列表清理和聊天火花設定。", @"info", @"changes.3", @"person.crop.circle")]),
            DY778Section(@"1.0-2 更新：", @"", @[
                DY778Row(@"直播自動點讚", @"新增雙擊啟動、次數及節奏設定，支援進度顯示與中途停止。", @"info", @"changes.2", @"hand.thumbsup")]),
            DY778Section(@"1.0-1 更新：", @"", @[
                DY778Row(@"基礎功能", @"提供訊息防撤回、編輯歷史、時間標籤、普通福袋助手及播放和快取設定。", @"info", @"changes.1", @"sparkles")])
        ];

    } else {
        self.title = @"關於插件";
        self.sections = @[
            DY778Section(@"版本資訊", @"", @[
                DY778Row(@"插件名稱", @"DY778", @"info", @"pluginName", @"app.badge"),
                DY778Row(@"版本號", DY778Version, @"info", @"pluginVersion", @"number.circle"),
                DY778Row(@"建置時間", DY778BuildTimeLabel(), @"info", @"buildTime", @"clock")]),
            DY778Section(@"項目與頻道", @"", @[
                DY778Row(@"開源專案", @"https://github.com/jijiang2333/DY778", @"link", @"https://github.com/jijiang2333/DY778", @"chevron.left.forwardslash.chevron.right"),
                DY778Row(@"TG 頻道", @"https://t.me/JiJiang_778", @"link", @"https://t.me/JiJiang_778", @"paperplane")]),
            DY778Section(@"使用指南", @"僅在抖音 39.9.0 版本測試使用，其他版本的相容性可能不同。", @[
                DY778Row(@"使用須知", @"個人學習使用、免費取得與版本說明", @"action", @"usageNotice", @"doc.text"),
                DY778Row(@"更新日誌", @"查看各版本的主要變化", @"nav", @"changelog", @"clock.arrow.circlepath"),
                DY778Row(@"使用說明", @"訊息留存、編輯歷史與常用設定", @"action", @"help", @"book.closed")]),
            DY778Section(@"偏好管理", @"重置僅恢復 DY778 設定，不刪除已儲存的訊息。", @[
                DY778Row(@"恢復預設設定", @"保留訊息記錄，關閉福袋自動參與", @"danger", @"reset", @"arrow.counterclockwise")])
        ];
    }
    if ([@[@"toast.preferences", @"liveAnalysisDisplay"] containsObject:self.page] && self.featureQuery.length) [self filterLocalSections];
    if ([self.page isEqual:@"home"] && self.featureQuery.length) [self applyFeatureSearch];
}

- (void)filterLocalSections {
    NSMutableArray *filtered = [NSMutableArray new];
    for (NSDictionary *section in self.sections) {
        NSMutableArray *rows = [NSMutableArray new];
        for (NSDictionary *row in section[@"rows"]) {
            NSMutableDictionary *search = [row mutableCopy];
            search[@"subtitle"] = [NSString stringWithFormat:@"%@ %@ %@",row[@"subtitle"] ?: @"",row[@"searchTerms"] ?: @"",row[@"key"] ?: @""];
            if ([row[@"key"] isEqual:DY778ToastEnabledKey] || DY778SettingsSearchScore(self.featureQuery, search)>0) [rows addObject:row];
        }
        if (rows.count) [filtered addObject:DY778Section(section[@"title"],section[@"footer"],rows)];
    }
    self.sections=filtered;
}

- (NSArray *)externalFeatureRows {
    NSMutableArray *rows=[NSMutableArray new];
    [rows addObject:@{@"name":@"直播資料分析 · ttwid · PK",@"path":@"直播",@"title":@"直播資料分析",@"kind":@"action",@"key":@"liveAnalysis"}];
    [rows addObject:@{@"name":@"粉絲團自動簽到",@"path":@"直播",@"title":@"粉絲團自動簽到",@"subtitle":@"主播多選 每日時間 免費簽到 靜默 跨日 前景",@"kind":@"nav",@"key":@"fansCheckin"}];
    [rows addObject:@{@"name":@"直播自動領積分",@"path":@"直播",@"title":@"直播自動領積分",@"subtitle":@"靜默領取 跨日 前景 完成提示",@"kind":@"nav",@"key":@"livePoints"}];
    [rows addObject:@{@"name":@"PK進度條",@"path":@"直播",@"title":@"PK進度條",@"subtitle":@"雙方真實值 精確分 比分 差值 膠囊",@"kind":@"nav",@"key":@"livePK"}];
    [rows addObject:@{@"name":@"連線主播人數",@"path":@"直播",@"title":@"連線主播人數",@"subtitle":@"PK 多人連線 線上人數 膠囊",@"kind":@"nav",@"key":@"seatAudience"}];
    NSArray *specs=@[
        @[@"列表清理",@"listClear",@"啟用列表清理",@0,@0],@[@"列表清理",@"listClear",@"目前清理任務",@0,@1],
        @[@"列表清理",@"listClear",@"清理推薦",@1,@0],@[@"列表清理",@"listClear",@"清理收藏作品與未分類收藏",@1,@1],
        @[@"列表清理",@"listClear",@"清理喜歡",@1,@2],@[@"列表清理",@"listClear",@"清理關注使用者 · 排除互關與特別關注",@2,@0],
        @[@"特別關注",@"radar",@"啟用特別關注",@0,@0],@[@"特別關注",@"radar",@"動態提醒",@0,@1],@[@"特別關注",@"radar",@"重新整理間隔",@0,@2],
        @[@"特別關注",@"radar",@"新增關注對象 · 抖音號 · 使用者 UID · 主頁分享連結",@1,@0],@[@"特別關注",@"radar",@"查看動態檔案",@3,@0],
        @[@"特別關注",@"radar",@"自動清理記錄天數",@3,@1],@[@"特別關注",@"radar",@"記錄上限",@3,@2],
        @[@"特別關注",@"radar",@"清空動態檔案",@3,@3],@[@"特別關注",@"radar",@"檢查到期對象",@3,@4],
        @[@"聊天火花",@"spark",@"啟用火花自訂",@0,@0],@[@"聊天火花",@"spark",@"恢復目前帳號全部火花",@1,@0],
        @[@"數字自訂",@"displayStats",@"啟用數字自訂",@0,@0],
        @[@"數字自訂",@"displayStats",@"主頁獲讚數",@1,@0],@[@"數字自訂",@"displayStats",@"主頁互關數",@1,@1],
        @[@"數字自訂",@"displayStats",@"主頁關注數",@1,@2],@[@"數字自訂",@"displayStats",@"主頁粉絲數",@1,@3],
        @[@"數字自訂",@"displayStats",@"按作品單獨設定數字",@2,@0],@[@"數字自訂",@"displayStats",@"通用點讚數",@2,@1],
        @[@"數字自訂",@"displayStats",@"通用評論數",@2,@2],@[@"數字自訂",@"displayStats",@"通用收藏數",@2,@3],
        @[@"數字自訂",@"displayStats",@"通用分享數",@2,@4],@[@"數字自訂",@"displayStats",@"通用播放數",@2,@5],
        @[@"數字自訂",@"displayStats",@"恢復目前帳號原狀",@3,@0]];
    for (NSArray *v in specs) [rows addObject:@{@"name":v[2],@"path":v[0],@"title":[NSString stringWithFormat:@"%@ › %@",v[0],v[2]],@"kind":@"searchExternal",@"key":v[1],@"section":v[3],@"row":v[4]}];

    for (NSArray *spec in @[@[@"快捷設定小窗",@"quickSettings.preferences",@"長按我 三指雙擊 即時設定"],@[@"Toast 提示中心",@"toast.preferences",@"提示總開關 分類 3x 快進"]])
        [rows addObject:@{@"name":spec[0],@"title":spec[0],@"subtitle":spec[2],@"path":@"工具與外觀",@"kind":@"nav",@"key":spec[1]}];
    return rows;
}
- (void)applyFeatureSearch {
    if (!self.featureIndex) {
        NSMutableArray *index=[NSMutableArray new]; NSMutableSet *seen=[NSMutableSet new];
        for (NSString *page in @[@"recall",@"edit",@"time",@"fans",@"shareParser",@"experimental",@"liveInfo",@"seatAudience",@"liveAnalysis",@"livePK",@"liveIdentity",@"liveEntries",@"liveTools",@"lamp",@"redEnvelope",@"superLucky",@"comments",@"aiComment",@"recording",@"profilePrivacy",@"accountSwitch",@"confirm",@"lucky",@"liveLike",@"playback",@"playbackScale",@"tabLabels",@"newGroupMute",@"commentVisibility",@"autoPlay",@"cache",@"appearance",@"quickSettings.preferences",@"toast.preferences",@"liveAnalysisDisplay",@"livePoints"]) {
            DY778SettingsViewController *source=[[DY778SettingsViewController alloc] initWithPage:page]; source.indexing=YES; [source buildSections];
            for (NSDictionary *section in source.sections) for (NSDictionary *row in section[@"rows"]) {
                if ([@[@"info",@"warning",@"link"] containsObject:row[@"kind"]] || ([row[@"kind"] isEqual:@"nav"] && ![@[@"liveEntries.appearance",@"aiComment.models",@"aiComment.toolbar"] containsObject:row[@"key"]]) || [seen containsObject:row[@"key"]]) continue;
                [seen addObject:row[@"key"]]; NSMutableDictionary *r=[row mutableCopy]; r[@"name"]=row[@"title"]; r[@"path"]=source.title ?: page;
                r[@"title"]=[NSString stringWithFormat:@"%@ › %@",r[@"path"],r[@"name"]]; [index addObject:r];
            }
        }
        [index addObjectsFromArray:[self externalFeatureRows]]; self.featureIndex=index;
    }
    NSMutableArray *matches=[NSMutableArray new];
    for (NSDictionary *row in self.featureIndex) {
        NSInteger score=DY778SettingsSearchScore(self.featureQuery,row); if (!score) continue;
        NSMutableDictionary *copy=[row mutableCopy]; copy[@"score"]=@(score); [matches addObject:copy];
    }
    [matches sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){ NSComparisonResult order=[b[@"score"] compare:a[@"score"]]; return order==NSOrderedSame ? [a[@"title"] localizedStandardCompare:b[@"title"]] : order; }];
    self.sections=@[DY778Section([NSString stringWithFormat:@"找到 %lu 項功能",(unsigned long)matches.count],matches.count ? @"開關與滑塊直接生效；點按數值可修改。需要確認的操作仍保留原確認步驟。" : @"試試更短的關鍵詞，例如：撤回、收藏、火花。",matches)];
}
- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text {
    NSString *query=[text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    self.featureQuery=query.length>128 ? [query substringToIndex:128] : query;
    if (!self.featureQuery.length) { [self.searchControllers removeAllObjects]; self.featureIndex=nil; }
    [self refresh];
}
- (void)searchBarTextDidBeginEditing:(UISearchBar *)bar { [bar setShowsCancelButton:YES animated:YES]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar { [bar resignFirstResponder]; }
- (void)searchBarCancelButtonClicked:(UISearchBar *)bar {
    bar.text=@""; self.featureQuery=nil; [self.searchControllers removeAllObjects]; [bar resignFirstResponder]; [bar setShowsCancelButton:NO animated:YES]; [self refresh];
}
- (void)viewDidDisappear:(BOOL)animated { [super viewDidDisappear:animated]; [self.searchControllers removeAllObjects]; if (self.featureQuery.length) self.needsRefresh=YES; }
- (UITableViewController *)searchSource:(NSDictionary *)row {
    if (!self.searchControllers) self.searchControllers=[NSMutableDictionary new]; NSString *page=row[@"key"];
    if ([page isEqual:@"radar"]) [DY778RadarMonitor.shared synchronizeAccount];
    UITableViewController *source=self.searchControllers[page]; if (source) return source;
    UIViewController *created=[page isEqual:@"radar"] ? [DY778RadarSettingsController new] :
        [page isEqual:@"listClear"] ? DY778ListClearSettingsController() : [page isEqual:@"displayStats"] ? DY778DisplayStatsController() : DY778SparkSettingsController();
    if (![created isKindOfClass:UITableViewController.class]) return nil;
    source=(UITableViewController *)created; [source loadViewIfNeeded]; self.searchControllers[page]=source; return source;
}
- (NSIndexPath *)searchPath:(NSDictionary *)row source:(UITableViewController *)source {
    if (!source) return nil;
    NSIndexPath *p=[NSIndexPath indexPathForRow:[row[@"row"] integerValue] inSection:[row[@"section"] integerValue]];
    return p.section<[source numberOfSectionsInTableView:source.tableView] && p.row<[source tableView:source.tableView numberOfRowsInSection:p.section] ? p : nil;
}
- (UITableViewCell *)searchExternalCell:(NSDictionary *)row {
    UITableViewController *source=[self searchSource:row]; NSIndexPath *p=[self searchPath:row source:source];
    UITableViewCell *cell=p ? [source tableView:source.tableView cellForRowAtIndexPath:p] : [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    if ([cell.contentConfiguration isKindOfClass:UIListContentConfiguration.class]) {
        UIListContentConfiguration *content=[(UIListContentConfiguration *)cell.contentConfiguration copy];
        content.text=row[@"title"]; content.textProperties.numberOfLines=0; content.textProperties.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        content.secondaryTextProperties.numberOfLines=0; cell.contentConfiguration=content;
    } else {
        cell.textLabel.text=row[@"title"]; cell.textLabel.numberOfLines=0; cell.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody]; cell.textLabel.adjustsFontForContentSizeCategory=YES;
        cell.detailTextLabel.numberOfLines=0;
    }
    cell.backgroundColor=DY778CardBackground();
    if (!p) { cell.detailTextLabel.text=@"進入功能頁查看目前設定"; cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator; }
    if ([cell.accessoryView isKindOfClass:UISwitch.class]) {
        UISwitch *toggle=(UISwitch *)cell.accessoryView; toggle.enabled=toggle.enabled && DY778CurrentAccountID().length>0;
    }
    return cell;
}
- (void)openSearchExternal:(NSDictionary *)row {
    UITableViewController *source=[self searchSource:row]; if (!source) return;
    DY778PresentController(self,source);
    void (^select)(void)=^{
        if (!source.viewIfLoaded.window || source.presentedViewController || (source.navigationController && source.navigationController.topViewController!=source)) return;
        NSIndexPath *p=[self searchPath:row source:source]; if (!p) return;
        [source.tableView scrollToRowAtIndexPath:p atScrollPosition:UITableViewScrollPositionMiddle animated:NO];
        UITableViewCell *cell=[source tableView:source.tableView cellForRowAtIndexPath:p];
        if (![cell.accessoryView isKindOfClass:UISwitch.class] && [source respondsToSelector:@selector(tableView:didSelectRowAtIndexPath:)]) [source tableView:source.tableView didSelectRowAtIndexPath:p];
    };
    id<UIViewControllerTransitionCoordinator> transition=source.transitionCoordinator ?: source.navigationController.transitionCoordinator;
    if (transition) [transition animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> context){ if (!context.isCancelled) select(); }];
    else dispatch_async(dispatch_get_main_queue(),select);
}

- (void)buildHeader {
    BOOL showsPreview = [@[@"time", @"recall", @"edit"] containsObject:self.page];
    BOOL about = [self.page isEqual:@"about"];
    BOOL searchable = [@[@"home", @"toast.preferences", @"liveAnalysisDisplay", @"fansCheckin", @"aiComment.models"] containsObject:self.page];
    UIView *container = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, showsPreview ? 160 : searchable ? 64 : .01)];
    container.backgroundColor = DY778Background(); container.opaque = YES; container.clipsToBounds = YES;
    self.tableView.tableHeaderView = container;
    if (searchable) {
        self.featureSearch=[UISearchBar new]; self.featureSearch.searchBarStyle=UISearchBarStyleMinimal;
        self.featureSearch.placeholder=[self.page isEqual:@"fansCheckin"] ? @"搜尋主播暱稱或 UID" : [self.page isEqual:@"home"] ? @"搜尋功能，例如：撤回、福袋、點讚" : [self.page isEqual:@"liveAnalysisDisplay"] ? @"搜尋顯示項目，例如：會員、貢獻" : @"搜尋提示分類，例如：倍速、評論"; self.featureSearch.accessibilityLabel=[self.page isEqual:@"fansCheckin"] ? @"搜尋主播暱稱或 UID" : @"搜尋DY778具體功能";
        self.featureSearch.delegate=self; self.featureSearch.text=self.featureQuery;
        if ([self.page isEqual:@"aiComment.models"]) {
            self.featureSearch.placeholder=@"搜尋模型 ID";
            self.featureSearch.accessibilityLabel=@"搜尋模型 ID";
            self.featureSearch.autocorrectionType=UITextAutocorrectionTypeNo;
        }
        self.featureSearch.autocapitalizationType=UITextAutocapitalizationTypeNone;
        self.featureSearch.translatesAutoresizingMaskIntoConstraints=NO;
        [container addSubview:self.featureSearch];
        UILayoutGuide *safe=container.safeAreaLayoutGuide;
        [NSLayoutConstraint activateConstraints:@[
            [self.featureSearch.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
            [self.featureSearch.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
            [self.featureSearch.topAnchor constraintEqualToAnchor:container.topAnchor constant:6],
            [self.featureSearch.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:-6]
        ]];
        [self sizeHeader]; return;
    }
    if (!showsPreview && !about) return;
    self.headerStack = [UIStackView new]; self.headerStack.axis = UILayoutConstraintAxisVertical;
    self.headerStack.translatesAutoresizingMaskIntoConstraints = NO; [container addSubview:self.headerStack];
    [NSLayoutConstraint activateConstraints:@[
        [self.headerStack.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:20],
        [self.headerStack.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-20],
        [self.headerStack.topAnchor constraintEqualToAnchor:container.topAnchor constant:about ? 24 : 8],
        [self.headerStack.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:about ? -24 : -8]
    ]];
    if (about) {
        self.headerStack.alignment = UIStackViewAlignmentCenter;
        self.aboutAvatar = [UIImageView new];
        self.aboutAvatar.contentMode = UIViewContentModeScaleAspectFill;
        self.aboutAvatar.layer.cornerRadius = 44; self.aboutAvatar.clipsToBounds = YES;
        self.aboutAvatar.isAccessibilityElement = YES; self.aboutAvatar.accessibilityLabel = @"目前帳號頭像";
        [NSLayoutConstraint activateConstraints:@[[self.aboutAvatar.widthAnchor constraintEqualToConstant:88], [self.aboutAvatar.heightAnchor constraintEqualToConstant:88]]];
        [self.headerStack addArrangedSubview:self.aboutAvatar];
        DY778LoadCurrentAccountAvatar(self.aboutAvatar);
        [self sizeHeader]; return;
    }
    [self updatePreview];
}
- (void)updatePreview {
    self.measuredHeaderWidth=0;
    self.tableView.tableHeaderView.backgroundColor = DY778Background();
    if (!self.headerStack) return;
    if ([self.page isEqual:@"about"]) { DY778LoadCurrentAccountAvatar(self.aboutAvatar); [self sizeHeader]; return; }
    if (!self.preview) {
        self.preview = [self.page isEqualToString:@"edit"] ? DY778CreateEditPreview() : DY778CreateTimePreview();
        if (self.preview) {
            self.preview.clipsToBounds = YES; [self.headerStack addArrangedSubview:self.preview];
            [self.preview.heightAnchor constraintGreaterThanOrEqualToConstant:150].active = YES;
        }
    }
    [self.preview setNeedsLayout]; [self sizeHeader];
}
- (void)sizeHeader {
    UIView *header = self.tableView.tableHeaderView; if (self.resizingHeader || (!self.headerStack && !self.featureSearch) || !header || self.tableView.bounds.size.width < 1) return;
    CGFloat width = self.tableView.bounds.size.width;
    UIContentSizeCategory category=self.traitCollection.preferredContentSizeCategory;
    if (width==self.measuredHeaderWidth && [category isEqual:self.measuredHeaderCategory]) return;
    self.resizingHeader = YES;
    self.measuredHeaderWidth=width; self.measuredHeaderCategory=category;
    CGSize fitted = self.featureSearch ? CGSizeMake(width, MAX(56, [self.featureSearch sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height + 12)) : [header systemLayoutSizeFittingSize:CGSizeMake(width, UILayoutFittingCompressedSize.height)
                       withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    if (fabs(header.frame.size.height - fitted.height) > .5 || fabs(header.frame.size.width - width) > .5) {
        [UIView performWithoutAnimation:^{ header.frame = CGRectMake(0, 0, width, fitted.height); self.tableView.tableHeaderView = header; }];
    }
    self.resizingHeader = NO;
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews]; [self sizeHeader];
    if (self.tableView.dragging || self.tableView.decelerating || !DY778QuickOwnsController(self.navigationController)) return;
    UIEdgeInsets insets=self.tableView.contentInset;

    CGFloat height=MIN(760,ceil(self.tableView.contentSize.height+insets.top+insets.bottom));
    if (height!=self.quickContentHeight) {
        self.quickContentHeight=height;
        [self.navigationController.parentViewController.view setNeedsLayout];
    }
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return self.sections.count; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return [self.sections[section][@"rows"] count]; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return self.sections[section][@"title"]; }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section { NSString *footer = self.sections[section][@"footer"]; return footer.length ? footer : nil; }
- (void)tableView:(UITableView *)tableView willDisplayFooterView:(UIView *)view forSection:(NSInteger)section {
    if (![view isKindOfClass:UITableViewHeaderFooterView.class] || section < 0 || (NSUInteger)section >= self.sections.count) return;
    UILabel *label = ((UITableViewHeaderFooterView *)view).textLabel;
    NSString *text = self.sections[section][@"footer"];
    NSArray *warnings = @[
        @"結果僅供參考，不保證準確。", @"未檢出不等於被遮蔽", @"也不保證所有帳號都能看到", @"後續仍可能因審核或分發變化而不可見",
        @"可能誤判或漏判", @"只整理已經載入的評論",
        @"實際可錄時長受裝置、空間及系統影響", @"編輯和發布仍以抖音允許的時長為準",
        @"最終顏色、圖示及發布是否接受取決於客戶端和服務端", @"缺失值不會按 0 處理"];
    for (NSDictionary *row in self.sections[section][@"rows"]) {
        if ([row[@"key"] isEqualToString:@"lucky.enabled"]) {
            warnings = @[@"免費評論和報名", @"超級福袋助手"]; break;
        }
        if ([@[@"redEnvelope.allowOneDiamond",@"lucky.allowFanJoin"] containsObject:row[@"key"]]) {
            warnings=@[@"扣 1 鑽",@"累計扣費"]; break;
        }
        if ([row[@"key"] isEqualToString:@"superLucky.enabled"]) {
            warnings = @[@"部分超級福袋任務可能附帶關注主播", @"請確認能夠接受後再啟用"]; break;
        }
        if ([row[@"key"] isEqualToString:@"liveTools.priority"]) {
            warnings = @[@"遊客或身份切換中暫停", @"開關保留", @"切回帳號後恢復"]; break;
        }
    }
    if ([self.sections[section][@"title"] isEqualToString:@"觀察記錄"])
        warnings=@[@"切換或離開直播間後清空"];
    if ([self.page isEqualToString:@"lamp"] && [self.sections[section][@"title"] isEqualToString:@"消費說明"])
        warnings=@[@"開啟即允許自動消費鑽石，每位符合條件的主播每天 1 鑽。"];
    label.attributedText = DY778WarningText(text, label.font, UIColor.secondaryLabelColor, warnings);
}
- (NSDictionary *)rowAt:(NSIndexPath *)path { return self.sections[path.section][@"rows"][path.row]; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    NSDictionary *row = [self rowAt:path]; NSString *kind = row[@"kind"], *key = row[@"key"];
    if ([kind isEqual:@"fansCheckinAnchor"]) {
        DY778FansRowCell *cell = [tableView dequeueReusableCellWithIdentifier:@"fansCheckinMember"];
        if (!cell) cell = [[DY778FansRowCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"fansCheckinMember"];
        [cell configureCheckinRow:row account:self.fansCheckinAccount selected:[self.fansCheckinSnapshot[@"selected"] containsObject:key]];
        return cell;
    }
    if ([kind isEqual:@"searchExternal"]) return [self searchExternalCell:row];
    if ([kind isEqualToString:@"slider"]) {
        DY778SliderCell *cell = [DY778SliderCell new]; cell.name.text = row[@"title"]; cell.preferenceKey = key; cell.unit = row[@"unit"];
        cell.slider.minimumValue = [row[@"min"] floatValue]; cell.slider.maximumValue = [row[@"max"] floatValue];
        cell.slider.value = DY778Number(key); cell.slider.accessibilityLabel = row[@"title"]; [cell updateValue]; return cell;
    }
    NSString *reuse=([kind isEqual:@"nav"] && [self.page isEqual:@"home"] && !self.featureQuery.length) ? @"DY778HomeNavigation" : nil;
    UITableViewCell *cell=reuse ? [tableView dequeueReusableCellWithIdentifier:reuse] : nil;
    if (!cell) cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:reuse];
    cell.backgroundColor = DY778CardBackground(); cell.textLabel.textColor = UIColor.labelColor;
    cell.textLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody]; cell.textLabel.adjustsFontForContentSizeCategory = YES;
    cell.textLabel.numberOfLines = 0; cell.textLabel.text = row[@"title"];
    cell.detailTextLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]; cell.detailTextLabel.adjustsFontForContentSizeCategory = YES;
    cell.detailTextLabel.numberOfLines = 0; cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
    cell.detailTextLabel.text = row[@"subtitle"]; cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    if ([@[@"redEnvelope.allowOneDiamond",@"lucky.allowFanJoin"] containsObject:key])
        cell.detailTextLabel.textColor=UIColor.systemRedColor;
    if ([key isEqualToString:@"lamp.autoRenew"])
        cell.detailTextLabel.attributedText=DY778WarningText(row[@"subtitle"],cell.detailTextLabel.font,
            UIColor.secondaryLabelColor,@[@"自動花費 1 鑽"]);
    cell.imageView.image = DY778MenuIcon(row[@"icon"]);
    cell.imageView.tintColor = DY778Accent();
    cell.contentView.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(17, 20, 17, 16);
    if ([kind isEqual:@"relayModel"]) {
        BOOL selected=[row[@"title"] isEqual:DY778String(@"aiComment.model")];
        cell.accessoryType=selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        cell.tintColor=DY778Accent();
        if (selected) cell.accessibilityTraits |= UIAccessibilityTraitSelected;
        return cell;
    }
    if ([kind isEqual:@"toolbarItem"]) {
        cell.accessoryType=UITableViewCellAccessoryNone;
        cell.showsReorderControl=path.section==0;
        return cell;
    }
    if ([kind isEqual:@"entryAppearance"] || [key isEqual:@"liveEntries.pickIcon"]) {
        NSString *identifier=[kind isEqual:@"entryAppearance"] ? key : [self liveEntryAppearanceItem][@"key"];
        UIImage *icon=DY778LiveEntryCustomizedIcon(identifier,nil);
        if (icon) {
            UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(28,28)];
            cell.imageView.image=[[renderer imageWithActions:^(__unused UIGraphicsImageRendererContext *context) {
                [icon drawInRect:CGRectMake(0,0,28,28)];
            }] imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
        }
        if ([key isEqual:@"liveEntries.pickIcon"] && self.entryIconLoading) {
            cell.userInteractionEnabled=NO;
            UIActivityIndicatorView *spinner=[[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
            spinner.color=DY778Accent();
            [spinner startAnimating];
            cell.accessoryView=spinner;
        }
    }
    if ([key isEqual:@"liveEntries.resetAppearance"]) cell.textLabel.textColor=UIColor.systemRedColor;
    if ([kind isEqualToString:@"commentPreview"]) {
        NSString *sample=[self commentSample];
        NSString *issue=DY778CommentPreviewIssue(sample);
        cell.detailTextLabel.text=issue.length ? [NSString stringWithFormat:@"%@\n輸入範例  %@",issue,sample] :
            [@"輸入範例  " stringByAppendingString:sample];
        cell.textLabel.attributedText=DY778CommentRenderedSample(sample);
        cell.accessoryType=UITableViewCellAccessoryNone;
        cell.selectionStyle=UITableViewCellSelectionStyleNone;
    } else if ([kind isEqualToString:@"commentPresetType"]) {
        NSDictionary *style=DY778CommentStyleForType((NSInteger)DY778Number(@"comments.presetType"));
        cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",style[@"name"],style[@"hint"]];
        cell.imageView.image=DY778MenuIcon(style[@"icon"]); cell.imageView.tintColor=UIColor.systemBlueColor;
    } else if ([kind isEqualToString:@"commentSymbol"]) {
        NSArray *rules=DY778CommentSymbolRules([DY778Preferences() objectForKey:@"comments.colorSymbols"]);
        NSDictionary *rule=rules[key.integerValue];
        NSDictionary *style=DY778CommentStyleForType([rule[@"type"] integerValue]);
        cell.detailTextLabel.text=[NSString stringWithFormat:@"%@文字%@ · %@",rule[@"open"],rule[@"close"],style[@"hint"]];
        cell.imageView.tintColor=UIColor.systemBlueColor;

    } else if ([kind isEqualToString:@"switch"]) {
        UISwitch *toggle = [UISwitch new];
        id stored = [DY778Preferences() objectForKey:key];
        BOOL defaultsOn = [key hasPrefix:@"toast."] || [key hasPrefix:@"quickSettings."] || [key hasPrefix:@"liveAnalysis.display."];
        toggle.on = defaultsOn ? (![stored isKindOfClass:NSNumber.class] || [stored boolValue]) : DY778Bool(key);
        if ([key hasPrefix:@"liveEntries.hideText."])
            toggle.on=DY778LiveEntryTextHidden([key substringFromIndex:@"liveEntries.hideText.".length]);

        if ([key isEqual:@"fansCheckin.enabled"]) {
            toggle.on = [self.fansCheckinSnapshot[@"enabled"] boolValue];
            toggle.enabled = [self fansCheckinScopeCurrent];
        }
        toggle.accessibilityIdentifier = key;
        toggle.onTintColor = DY778Accent();
        toggle.accessibilityLabel = row[@"title"];
        toggle.accessibilityHint = row[@"subtitle"];
        objc_setAssociatedObject(toggle, @selector(toggleChanged:), key, OBJC_ASSOCIATION_COPY_NONATOMIC);
        [toggle addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle; cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else if ([kind isEqualToString:@"choice"]) {
        id value = [DY778Preferences() objectForKey:key]; NSUInteger index = [row[@"values"] indexOfObject:value];
        cell.detailTextLabel.text = index != NSNotFound ? row[@"labels"][index] : [NSString stringWithFormat:@"自訂 · %@", value ?: @""];
        if ([key isEqual:@"comments.presetPattern"] && index!=NSNotFound && index<DY778CommentPresetPatterns().count) {
            NSDictionary *pattern=DY778CommentPresetPatterns()[index];
            cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",pattern[@"name"],pattern[@"hint"]];
        }
    } else if ([kind isEqualToString:@"number"]) {
        long long value = (long long)DY778Number(key);
        NSString *unit = [key isEqualToString:@"liveLike.target"] ? @"次" : ([key hasSuffix:@"MB"] ? @"MB" : ([key hasSuffix:@"retentionDays"] ? @"天" : @"條"));
        if ([key isEqualToString:@"liveLike.target"]) value = DY778LiveLikeTarget(DY778Number(key));
        if ([key isEqual:@"livePoints.checkMinutes"]) { value=DY778LivePointsMinutes(DY778Number(key)); unit=@"分鐘"; }
        if (DY778TimingNumberKey(key)) unit=@"秒";
        if ([key hasSuffix:@".drawReminderSeconds"]) { value=DY778DrawReminderSeconds([DY778Preferences() objectForKey:key]); unit=@"秒"; }
        cell.detailTextLabel.text = value == 0 ? @"不限制 · 點擊自訂" : [NSString stringWithFormat:@"%lld %@ · 點擊修改", value, unit];
    } else if ([kind isEqualToString:@"color"]) {
        cell.detailTextLabel.text = [DY778String(key) uppercaseString];
        UIView *swatch = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 28, 28)];
        swatch.backgroundColor = DY778ColorFromHex(DY778String(key), DY778Accent()); swatch.layer.cornerRadius = 14;
        swatch.layer.borderWidth = 1; swatch.layer.borderColor = [UIColor.separatorColor resolvedColorWithTraitCollection:self.traitCollection].CGColor;
        cell.accessoryView = swatch;
    } else if ([kind isEqualToString:@"danger"]) { cell.textLabel.textColor = UIColor.systemRedColor; cell.imageView.tintColor = UIColor.systemRedColor; }
    if ([kind isEqualToString:@"warning"]) {
        cell.textLabel.textColor = UIColor.systemRedColor;
        cell.detailTextLabel.textColor = UIColor.systemRedColor;
        cell.imageView.tintColor = UIColor.systemRedColor;
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.accessoryView = nil;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    if ([key isEqual:@"playback.audioBoost"] && [kind isEqual:@"choice"] && DY778Number(key)>0) {
        BOOL custom=![@[@30,@50,@100,@150,@200] containsObject:[DY778Preferences() objectForKey:key]];
        cell.detailTextLabel.text=[NSString stringWithFormat:@"%@+%.0f%%",custom ? @"自訂 · " : @"",DY778Number(key)];
    }
    if ([key isEqual:@"feed.lowLikes.minimum"]) cell.detailTextLabel.text=[NSString stringWithFormat:@"%.0f 讚 · 低於此數才過濾",DY778Number(key)];
    if ([key isEqualToString:@"recall.badgeText"]) cell.detailTextLabel.text = DY778RecallMarkerText();
    if ([key isEqualToString:@"edit.badgeText"]) cell.detailTextLabel.text = DY778EditMarkerText();
    if ([key isEqualToString:@"customPlaybackRate"]) cell.detailTextLabel.text = [NSString stringWithFormat:@"目前 %g× · 點擊輸入", DY778Number(@"playback.longPressRate")];
    if ([key isEqualToString:@"customDefaultPlaybackRate"]) cell.detailTextLabel.text = [NSString stringWithFormat:@"目前 %g× · 點擊輸入", DY778Number(@"playback.defaultRate")];
    if ([key isEqualToString:@"customCacheHours"]) cell.detailTextLabel.text = DY778Number(@"cache.maxAgeHours") > 0 ? [NSString stringWithFormat:@"目前 %.0f 小時 · 點擊修改", DY778Number(@"cache.maxAgeHours")] : @"從不按時間清理 · 點擊輸入";
    if ([key isEqualToString:@"archive"]) cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu 條已撤回記錄 · 點擊查看", (unsigned long)DY778RecallCount()];
    if ([kind isEqualToString:@"nav"] && ![key isEqualToString:@"appearance"] && ![key isEqualToString:@"about"] && ![key isEqualToString:@"changelog"] && ![key isEqual:@"experimental"] && ![@[@"aiComment.models",@"quickSettings.preferences",@"toast.preferences",@"liveAnalysisDisplay",@"liveEntries.appearance"] containsObject:key]) {
        if ([key isEqual:@"liveEntries"]) {
            cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@", DY778Bool(@"liveEntries.collect") ? @"已合併收納" : @"獨立顯示", DY778Bool(@"liveEntries.snapToEdge") ? @"自動貼邊" : @"自由放置"];
            return cell;
        }
        if ([key isEqual:@"shareParser"]) {
            cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",DY778Bool(@"shareParser.showParserButton") ? @"已開啟" : @"未開啟",row[@"subtitle"]]; return cell;
        }
        if ([key isEqual:@"playbackScale"]) {
            cell.detailTextLabel.text=[NSString stringWithFormat:@"右側欄 %.0f%% · 暱稱 %.0f%% · 文案 %.0f%%",DY778Number(@"playbackScale.right")*100,DY778Number(@"playbackScale.nickname")*100,DY778Number(@"playbackScale.caption")*100]; return cell;
        }
        if ([key isEqual:@"lamp"]) {
            cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",DY778Bool(@"lamp.autoRenew") ? @"已開啟" : @"未開啟",row[@"subtitle"]]; return cell;
        }
        if ([key isEqual:@"newGroupMute"]) {
            NSUInteger enabled=(NSUInteger)DY778Bool(@"messages.autoMuteNewGroups")+(NSUInteger)DY778Bool(@"messages.foldKeepNotifications");
            cell.detailTextLabel.text=enabled ? [NSString stringWithFormat:@"已開啟 %lu 項 · %@",(unsigned long)enabled,row[@"subtitle"]] : row[@"subtitle"]; return cell;
        }
        if ([key isEqual:@"tabLabels"]) {
            cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",(DY778Bool(@"tabLabels.enabled") || DY778Bool(@"tabLabels.hideBadges")) ? @"已開啟" : @"未開啟",row[@"subtitle"]]; return cell;
        }
        if ([key isEqual:@"accountSwitch"]) {
            cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",DY778Bool(@"account.quickSwitch") ? @"已開啟" : @"未開啟",row[@"subtitle"]]; return cell;
        }
        if ([key isEqual:@"profilePrivacy"]) {
            BOOL on=DY778Bool(@"profile.defaultWorks") || DY778Bool(@"privacy.disableVisitUpload") || DY778Bool(@"privacy.disableViewUpload");
            cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",on ? @"已開啟" : @"未開啟",row[@"subtitle"]]; return cell;
        }
        if ([key isEqual:@"comments"] || [key isEqual:@"recording"]) {
            BOOL on=[key isEqual:@"recording"] ? DY778Bool(@"record.extendedDuration") :
                (DY778Bool(@"comments.visibilityEnabled") || DY778Bool(@"comments.enabled") || DY778Bool(@"comments.sortEnabled") ||
                 [@[@"symbols",@"preset"] containsObject:DY778String(@"comments.publishColor")]);
            cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",on ? @"已開啟" : @"未開啟",row[@"subtitle"]]; return cell;
        }
        if ([key isEqual:@"fansCheckin"]) {
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ · %@", [DY778FansCheckinSnapshot()[@"enabled"] boolValue] ? @"已開啟" : @"未開啟", row[@"subtitle"]]; return cell;
        }
        NSString *enabledKey = [key stringByAppendingString:@".enabled"];
        if ([key isEqualToString:@"commentVisibility"]) enabledKey = @"comments.visibilityEnabled";
        if ([key isEqualToString:@"experimental"]) enabledKey = @"experimental.skipAds";
        if ([key isEqual:@"liveInfo"] || [key isEqual:@"liveIdentity"] || [key isEqual:@"liveTools"] || [key isEqual:@"confirm"] || [key isEqual:@"radar"]) {
            BOOL on = [key isEqual:@"radar"] ? [DY778RadarStore.shared.options[@"enabled"] boolValue] :
                [key isEqual:@"liveInfo"] ?
                    (DY778Bool(@"liveInfo.viewers") || DY778Bool(@"liveInfo.cardDuration") || DY778Bool(@"liveInfo.duration")) :
                [key isEqual:@"liveIdentity"] ? (DY778Bool(@"liveTools.stealth") || DY778Bool(@"liveTools.identityButton") || DY778Bool(@"liveTools.cardIdentity")) :
                [key isEqual:@"liveTools"] ? DY778Bool(@"liveTools.scheduler") :
                    (DY778Bool(@"confirm.like") || DY778Bool(@"confirm.favorite") || DY778Bool(@"confirm.follow") || DY778Bool(@"confirm.commentLike") || DY778Bool(@"confirm.commentDislike"));
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ · %@", on ? @"已開啟" : @"未開啟", row[@"subtitle"]]; return cell;
        }
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ · %@", ([key isEqualToString:@"playback"] ? (DY778Bool(@"playback.stopAtEnd") || DY778Bool(@"playback.longPressEnabled") || DY778Bool(@"playback.defaultEnabled") || DY778Bool(@"playback.keepHomeOnRetap") || DY778Bool(@"playback.disableHomeDoubleColumn") || DY778Bool(@"playback.disableRecommendPullRefresh") || DY778Bool(@"playback.blockAutoLive") || DY778Bool(@"playback.hideLiveEntryTip") || DY778Bool(@"playback.homeFullscreen") || DY778Bool(@"playback.hideNowPlaying") || DY778Bool(@"playback.skipAdChapters") || DY778Bool(@"caption.disableSearchJump") || DY778Bool(@"playback.splitHorizontalSwipe") || DY778Bool(@"playback.pinchLock") || DY778Bool(@"feed.seen.enabled") || DY778Bool(@"feed.lowLikes.enabled") || DY778Bool(@"tabLabels.hideBadges") || DY778Bool(@"tabLabels.enabled") || DY778Number(@"playback.tabBarStyle")>0 || DY778Number(@"playback.audioBoost")>0) : DY778Bool(enabledKey)) ? @"已開啟" : @"未開啟", row[@"subtitle"]];
    }
    if ([kind isEqualToString:@"info"]) { cell.accessoryType = UITableViewCellAccessoryNone; cell.selectionStyle = UITableViewCellSelectionStyleNone; }
    if ([kind isEqualToString:@"link"]) { cell.accessibilityTraits |= UIAccessibilityTraitLink; cell.detailTextLabel.textColor = DY778Accent(); }
    if (!DY778StyleRowEnabled(row)) {
        cell.userInteractionEnabled=NO;
        cell.accessibilityTraits |= UIAccessibilityTraitNotEnabled;
        cell.accessoryType=UITableViewCellAccessoryNone;
        cell.selectionStyle=UITableViewCellSelectionStyleNone;
        cell.textLabel.textColor=UIColor.tertiaryLabelColor;
        cell.detailTextLabel.textColor=UIColor.tertiaryLabelColor;
        cell.imageView.tintColor=UIColor.tertiaryLabelColor;
    }
    if ([key isEqual:@"fansCheckin.refreshRoster"]) {
        cell.userInteractionEnabled = !self.fansRosterLoading && [self fansCheckinScopeCurrent];
        if (self.fansRosterLoading) {
            UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
            spinner.color = DY778Accent(); [spinner startAnimating]; cell.accessoryView = spinner;
            cell.accessibilityValue = @"正在重新整理";
        }
    }
    if ([key isEqual:@"fansCheckin.catchUp"]) {
        cell.userInteractionEnabled = [self fansCheckinScopeCurrent] && ![self.fansCheckinSnapshot[@"catching_up"] boolValue];
        if ([self.fansCheckinSnapshot[@"catching_up"] boolValue]) {
            UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
            spinner.color = DY778Accent(); [spinner startAnimating]; cell.accessoryView = spinner;
            cell.accessibilityValue = @"正在補簽";
        }
    }
    [self configureCacheCell:cell key:key];
    return cell;
}
- (void)toggleChanged:(UISwitch *)toggle {
    NSString *key = objc_getAssociatedObject(toggle, @selector(toggleChanged:));
    NSString *peer = [key isEqual:@"autoPlay.enabled"] ? @"playback.stopAtEnd" :
        [key isEqual:@"playback.stopAtEnd"] ? @"autoPlay.enabled" : nil;
    if (toggle.on && peer && DY778Bool(peer)) {
        [toggle setOn:DY778Bool(key) animated:YES];
        BOOL autoplay = [key isEqual:@"autoPlay.enabled"];
        NSString *selected = autoplay ? @"自動播放" : @"播完自動暫停";
        NSString *other = autoplay ? @"播完自動暫停" : @"自動播放";
        NSString *message = [NSString stringWithFormat:@"「%@」已開啟。自動播放會在作品結束後切換下一條，播完自動暫停會停留在目前作品，兩項無法同時生效。\n\n確認後將開啟「%@」並關閉「%@」。取消則保留目前設定。", other, selected, other];
        __weak typeof(self) weakSelf = self;
        DY778ConfirmEmphasized(self, @"播放設定衝突", message,
            [@"開啟" stringByAppendingString:selected], @[other, selected], ^{
                DY778Set(key, @YES);
                [weakSelf refresh];
            });
        return;
    }
    if ([key isEqual:@"fansCheckin.enabled"]) {
        [self saveFansCheckinSelected:nil minutes:nil enabled:@(toggle.on)]; return;
    }

    if ([key isEqualToString:@"liveTools.stealth"] && toggle.on && DY778LiveToolsHasOpenRoom()) {
        [toggle setOn:DY778Bool(key) animated:YES];
        DY778ShowNotice(self, @"請使用房內身份按鈕", @"目前正在觀看直播。請返回直播間，點擊身份按鈕切換；也可以退出直播間後在此修改。");
        return;
    }
    if (toggle.on && [key isEqualToString:@"liveTools.stealth"]) {
        NSString *problem = DY778LiveGuestConfigurationProblem();
        if (problem) {
            [toggle setOn:NO animated:YES];
            DY778ShowNotice(self, @"遊客模式暫未就緒", problem);
            return;
        }
        [toggle setOn:NO animated:YES];
        __weak typeof(self) weakSelf = self;
        DY778ConfirmDelayedEmphasized(self, @"隱身進入",
            @"開啟後按「預設進入身份」決定新直播間身份；從直播卡片進入仍按卡片選擇。卡片身份入口與房內身份入口有各自開關，無需綁定此開關。\n\n帳號身份下，已開啟的紅包、福袋、超級福袋和定時彈幕繼續按設定執行。只有遊客身份或切換身份期間暫停，設定開關保持原樣，切回帳號後恢復。遊客 ttwid 失效時請退出直播間更新。",
            @[@"帳號身份下", @"只有遊客身份或切換身份期間暫停", @"設定開關保持原樣"], 2, ^{
                if (DY778LiveToolsHasOpenRoom() || DY778LiveGuestConfigurationProblem()) {
                    DY778Toast(@"狀態已變化，請退出直播間並檢查遊客配置後再開啟");
                    [weakSelf.tableView reloadData];
                    return;
                }
                DY778Set(@"liveTools.stealth", @YES);
                [weakSelf refresh];
            });
        return;
    }
    if (toggle.on && [key isEqualToString:@"lucky.enabled"] && !DY778Bool(@"lucky.enableNoticeShown")) {
        [toggle setOn:NO animated:YES];
        __weak typeof(self) weakSelf = self;
        DY778ConfirmDelayedEmphasized(self, @"福袋助手 · 參與範圍", @"本入口處理普通福袋。超級福袋請在獨立的「超級福袋助手」中設定。\n\n普通福袋會按本場要求傳送評論並報名。關注主播和加入粉絲團預設關閉。開啟加入粉絲團後，每次新加入扣 1 鑽。自動模式會在本場 1 鑽入團彈窗選擇「確認並不再提醒」。等級不足、其他消費或條件無法確認時跳過。\n\n已持有本主播的有效燈牌且等級達標時，可繼續報名。自動模式不展示報名過程，參與成功或燈牌資格不符時簡短提示，同場不重複提醒。", @[@"每次新加入扣 1 鑽", @"超級福袋助手"], 2, ^{
            [DY778Preferences() setBool:YES forKey:@"lucky.enableNoticeShown"];
            DY778Set(@"lucky.enabled", @YES);
            if (DY778LiveToolsHasOpenRoom() && DY778LiveIdentityAutomaticActionsPaused())
                DY778ShowNotice(weakSelf, @"自動任務已保留", @"目前房間為遊客身份或正在切換身份，福袋自動參與暫時暫停。使用帳號身份後恢復，設定開關保持開啟，無需關閉隱身進入。");
            [weakSelf.tableView reloadData];
        });
        return;
    }
    DY778Set(key, @(toggle.on));
    if (toggle.on && ([key isEqualToString:@"liveTools.scheduler"] || [key isEqualToString:@"lucky.enabled"] ||
        [key isEqualToString:@"redEnvelope.enabled"] || [key isEqualToString:@"redEnvelope.autoClaim"] ||
        [key isEqualToString:@"superLucky.enabled"]) &&
        (DY778LiveToolsHasOpenRoom() && DY778LiveIdentityAutomaticActionsPaused())) {
        DY778ShowNotice(self, @"自動任務已保留", @"目前房間為遊客身份或正在切換身份，自動任務暫時暫停。使用帳號身份後恢復，設定開關保持開啟，無需關閉隱身進入。");
    }
    if (toggle.on && [key isEqual:@"liveAnalysis.enabled"]) {
        DY778LARetryVisitorOnNextRequest(); DY778LAPrepareSession(nil);
    }
    if (toggle.on && [key isEqualToString:@"recall.enabled"] && !DY778Bool(@"recall.enableNoticeShown")) {
        [DY778Preferences() setBool:YES forKey:@"recall.enableNoticeShown"];
        DY778ShowNotice(self, @"訊息留存已開啟", @"全部會話預設啟用。開啟聊天右上角 ··· → 本會話防撤回，可以單獨關閉或重新開啟。\n\n從現在起儲存本機收到的訊息。撤回提醒可以在本頁單獨開啟。");
    }
    if (toggle.on && [key isEqualToString:@"recall.notifications"]) DY778RequestRecallNotificationPermission(self);
    if (toggle.on && [key isEqualToString:@"edit.notifications"]) DY778RequestEditNotificationPermission(self);
}
- (NSString *)commentSample {
    NSString *custom=DY778String(@"comments.colorSample");
    if (custom.length) return custom;
    if (![DY778String(@"comments.publishColor") isEqual:@"symbols"]) return @"祝你天天開心";
    NSArray *rules=DY778CommentSymbolRules([DY778Preferences() objectForKey:@"comments.colorSymbols"]);
    NSMutableString *sample=[@"吉吉" mutableCopy];
    NSArray *words=@[@"祝",@"你",@"天天",@"開心",@"呀",@"順利",@"如意",@"平安"];
    for (NSUInteger i=0;i<MIN(rules.count,words.count);i++) [sample appendFormat:@"%@%@%@",rules[i][@"open"],words[i],rules[i][@"close"]];
    return sample;
}
- (void)editCommentSymbols:(NSUInteger)index {
    DY778PresentCommentSymbolEditor(self,index);
}
- (void)editCommentSample {
    DY778CommentSampleEditor *editor=[DY778CommentSampleEditor new];
    editor.initialSample=[self commentSample];
    DY778PresentController(self,editor);
}
- (void)editGuestTTWID {
    if (DY778LiveToolsHasOpenRoom()) {
        DY778ShowNotice(self, @"請先退出直播間", @"退出目前直播間後再修改遊客 ttwid。");
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"遊客 ttwid"
        message:@"請填獨立遊客會話的 ttwid 純值或 ttwid=值。不要填完整 Cookie，也不要使用目前登入帳號的 ttwid。內容僅儲存在本機。"
        preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle = DY778InterfaceStyle(); alert.view.tintColor = DY778Accent();
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = DY778String(@"liveTools.ttwid"); field.placeholder = @"ttwid=…";
        field.secureTextEntry = YES; field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
        field.accessibilityLabel = @"遊客 ttwid";
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"儲存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSString *input = weakAlert.textFields.firstObject.text ?: @"";
        NSString *value = DY778LiveGuestNormalizeTTWID(input);
        if (DY778LiveToolsHasOpenRoom()) { DY778Toast(@"請先退出直播間"); return; }
        if (value) {
            DY778Set(@"liveTools.ttwid", value);
            [weakSelf refresh];
        } else if (!input.length) {
            DY778Set(@"liveTools.stealth", @NO);
            DY778Set(@"liveTools.ttwid", @"");
            [weakSelf refresh];
        } else {
            DY778Toast(@"格式無效：只接受單個 ttwid，不接受完整 Cookie");
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)editNumber:(NSDictionary *)row {
    NSString *key = row[@"key"]; self.numberKey = key;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:row[@"title"]
        message:@"輸入 0 表示不限制。" preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle = DY778InterfaceStyle(); alert.view.tintColor = DY778Accent(); self.numberAlert = alert;
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = [NSString stringWithFormat:@"%.0f", [key hasSuffix:@".drawReminderSeconds"] ? (double)DY778DrawReminderSeconds([DY778Preferences() objectForKey:key]) : DY778Number(key)]; field.keyboardType = UIKeyboardTypeNumberPad;
        if ([key isEqual:@"livePoints.checkMinutes"]) field.text=[@(DY778LivePointsMinutes(DY778Number(key))) stringValue];
        if ([key isEqual:@"playback.audioBoost"] && DY778Number(key)==0) field.text=@"30";
        field.clearButtonMode = UITextFieldViewModeWhileEditing; field.accessibilityLabel = row[@"title"];
        [field addTarget:self action:@selector(numberChanged:) forControlEvents:UIControlEventEditingChanged];
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"儲存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        if ([key isEqual:@"livePoints.checkMinutes"]) {
            NSUInteger minutes; if (DY778LivePointsParseMinutes(weakSelf.numberAlert.textFields.firstObject.text,&minutes)) DY778Set(key,@(minutes));
            return;
        }
        long long value = weakSelf.numberAlert.textFields.firstObject.text.longLongValue;
        if (DY778TimingNumberKey(key)) {
            if (DY778TaskSecondsTextValid(weakSelf.numberAlert.textFields.firstObject.text)) DY778Set(key,@(value));
            return;
        }
        if ([key hasSuffix:@".drawReminderSeconds"]) {
            NSInteger seconds=15; if (!DY778DrawReminderParseSeconds(weakSelf.numberAlert.textFields.firstObject.text,&seconds)) return;
            DY778Set(key,@(seconds)); return;
        }
        double previous = DY778Number(key);
        if (([key hasPrefix:@"recall."] || [key hasPrefix:@"edit."]) && value > 0 && (previous == 0 || value < previous)) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                NSString *message = @"超出限制的舊記錄將被清理，此操作無法恢復。";
                DY778Confirm(weakSelf, @"應用新的儲存限制？", message, @"應用限制", YES, ^{ DY778Set(key, @(value)); });
            });
        } else DY778Set(key, @(value));
    }]];
    [self numberChanged:alert.textFields.firstObject]; [self presentViewController:alert animated:YES completion:nil];
}
- (void)numberChanged:(UITextField *)field {
    NSString *text = field.text ?: @"";
    if ([self.numberKey isEqual:@"livePoints.checkMinutes"]) {
        self.numberAlert.actions.lastObject.enabled=DY778LivePointsParseMinutes(text,NULL);
        self.numberAlert.message=@"請輸入 1–1440 的整數（分鐘）。從上一輪結束起計時，修改不會重複領取。";
        return;
    }

    if ([self.numberKey isEqual:@"playback.audioBoost"] || [self.numberKey isEqual:@"feed.lowLikes.minimum"]) {
        BOOL audio=[self.numberKey isEqual:@"playback.audioBoost"];
        NSUInteger min=audio ? 30 : 1,max=audio ? 300 : 1000000000;
        BOOL valid=text.length && text.length<=10 && [text rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location==NSNotFound && text.longLongValue>=(long long)min && text.longLongValue<=(long long)max;
        self.numberAlert.actions.lastObject.enabled=valid;
        self.numberAlert.message=audio ? @"請輸入 30–300 的整數（單位 %），例如 65 表示 +65%。儲存後立即生效；取消保留原值。高增益可能改變音色，建議從較低值開始。關閉增強請在檔位中選擇「停用」。" : @"請輸入 1–1000000000 的整數（單位：讚），預設 1000。低於門檻才過濾，等於門檻保留；需開啟「推薦過濾低讚」。";
        return;
    }
    if (DY778TimingNumberKey(self.numberKey)) {
        self.numberAlert.actions.lastObject.enabled=DY778TaskSecondsTextValid(text);
        self.numberAlert.message=@"請輸入 1–86400 的整數，單位為秒。";
        return;
    }
    if ([self.numberKey hasSuffix:@".drawReminderSeconds"]) {
        self.numberAlert.actions.lastObject.enabled=DY778DrawReminderParseSeconds(text,NULL);
        self.numberAlert.message=@"請輸入 15–30 的整數，單位為秒，預設 15 秒。儲存後立即作用於尚未提醒的福袋；已提醒的不會重複彈出。";
        return;
    }
    if ([self.numberKey isEqualToString:@"liveLike.target"]) {
        NSCharacterSet *invalid = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
        BOOL valid = text.length > 0 && text.length <= 4 && [text rangeOfCharacterFromSet:invalid].location == NSNotFound &&
            text.longLongValue >= 1 && text.longLongValue <= DY778LiveLikeMaximumTarget;
        self.numberAlert.actions.lastObject.enabled = valid;
        self.numberAlert.message = @"請輸入 1–9999 的整數，預設 100。達到本輪目標並完成提交後停止；修改次數會結束正在進行的任務。";
        return;
    }
    NSUInteger maximum = [self.numberKey hasSuffix:@"MB"] ? 1048576 : ([self.numberKey isEqualToString:@"cache.maxAgeHours"] ? 876000 : ([self.numberKey hasSuffix:@"retentionDays"] ? 36500 : 10000000));
    NSCharacterSet *invalid = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    BOOL valid = text.length > 0 && text.length <= 8 && [text rangeOfCharacterFromSet:invalid].location == NSNotFound && text.longLongValue <= (long long)maximum;
    self.numberAlert.actions.lastObject.enabled = valid;
    self.numberAlert.message = valid ? ([self.numberKey isEqualToString:@"cache.maxAgeHours"] ? @"輸入小時數。0 表示從不按時間清理，容量限制仍獨立生效。" : @"輸入 0 表示不限制。清理會優先處理較舊的內容。") : [NSString stringWithFormat:@"請輸入 0–%lu 的整數，0 表示不限制。", (unsigned long)maximum];
    if (valid && [self.numberKey isEqualToString:@"cache.maxMB"]) self.numberAlert.message = [NSString stringWithFormat:@"單位 MB · 目前 %@\n0 表示不限容量，插件配置不計入。", text.longLongValue ? DY778CacheFormatBytes(text.longLongValue * 1048576ULL) : @"不限制"];
}
- (void)editTabLabel:(NSDictionary *)row {
    NSString *itemKey=row[@"itemKey"],*original=row[@"originalTitle"] ?: row[@"title"];
    id stored=[DY778Preferences() objectForKey:@"tabLabels.rules"];
    id rule=[stored isKindOfClass:NSDictionary.class] ? stored[itemKey] : nil;
    if (![rule isKindOfClass:NSDictionary.class]) rule=@{};
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:original
        message:@"自訂只改變顯示文字，仍跳轉到原欄目。最多12個字元，留空儲存則跟隨整體設定。"
        preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle=DY778InterfaceStyle(); alert.view.tintColor=DY778Accent();
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text=DY778TabBarLabelNormalizeTitle(rule[@"title"]); field.placeholder=@"輸入自訂名稱";
        field.autocorrectionType=UITextAutocorrectionTypeNo;
    }];
    __weak UIAlertController *weakAlert=alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"儲存自訂名稱" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        DY778TabBarLabelSetRule(itemKey,@"custom",weakAlert.textFields.firstObject.text,original);
    }]];
    NSArray *titles=@[@"跟隨整體設定",@"保留原文字",@"隱藏文字（仍可點擊）"];
    NSArray *modes=@[@"inherit",@"native",@"hidden"];
    for (NSUInteger i=0;i<modes.count;i++) {
        NSString *mode=modes[i];
        [alert addAction:[UIAlertAction actionWithTitle:titles[i] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            DY778TabBarLabelSetRule(itemKey,mode,nil,original);
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)editMarker:(NSString *)key {
    BOOL edit = [key isEqual:@"edit.badgeText"];
    NSString *fallback = edit ? @"編輯歷史" : @"已撤回";
    NSString *title = edit ? @"編輯標記文字" : @"撤回標記文字";
    NSString *message = [NSString stringWithFormat:@"支援文字與表情，最多 12 個字元。換行自動合併，留空恢復「%@」；較長文字會自動省略以避讓訊息。%@", fallback, edit ? @"後方保留編輯次數。" : @""];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle = DY778InterfaceStyle(); alert.view.tintColor = DY778Accent();
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = edit ? DY778EditMarkerText() : DY778RecallMarkerText(); field.placeholder = fallback;
        field.clearButtonMode = UITextFieldViewModeWhileEditing; field.accessibilityLabel = title;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:@"儲存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) { DY778Set(key, weakAlert.textFields.firstObject.text); }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)editPlaybackRate:(NSString *)key {
    self.rateKey = key;
    BOOL normal = [key isEqualToString:@"playback.defaultRate"];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:normal ? @"影片預設倍速" : @"長按播放速度" message:@"輸入 1–3 之間的倍數，最多兩位小數，例如 1.25 或 2.50。" preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle = DY778InterfaceStyle(); alert.view.tintColor = DY778Accent(); self.rateAlert = alert;
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = [NSString stringWithFormat:@"%g", DY778Number(key)];
        field.keyboardType = UIKeyboardTypeDecimalPad; field.clearButtonMode = UITextFieldViewModeWhileEditing;
        field.accessibilityLabel = normal ? @"預設播放倍數" : @"長按速度倍數";
        [field addTarget:self action:@selector(rateChanged:) forControlEvents:UIControlEventEditingChanged];
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"儲存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSString *value = [weakSelf.rateAlert.textFields.firstObject.text stringByReplacingOccurrencesOfString:@"," withString:@"."];
        DY778Set(key, @(value.doubleValue));
    }]];
    [self rateChanged:alert.textFields.firstObject]; [self presentViewController:alert animated:YES completion:nil];
}
- (void)rateChanged:(UITextField *)field {
    NSString *text = [field.text stringByReplacingOccurrencesOfString:@"," withString:@"."] ?: @"";
    NSScanner *scanner = [NSScanner scannerWithString:text]; scanner.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    double rate = 0;
    BOOL valid = text.length > 0 && text.length <= 8 && [scanner scanDouble:&rate] && scanner.isAtEnd && isfinite(rate) && rate >= 1 && rate <= 3 && fabs(rate * 100 - round(rate * 100)) < .000001;
    self.rateAlert.actions.lastObject.enabled = valid;
    self.rateAlert.message = valid ? ([self.rateKey isEqualToString:@"playback.defaultRate"] ? [NSString stringWithFormat:@"開啟預設倍速後，影片作品以 %g× 播放。", rate] : [NSString stringWithFormat:@"長按加速時使用 %g×。", rate]) : @"請輸入 1–3 之間的倍數，最多兩位小數，例如 1.25 或 2.50。";
}
- (void)configureCacheCell:(UITableViewCell *)cell key:(NSString *)key {
    NSDictionary *statistics = self.cacheStatistics;
    BOOL busy = [statistics[@"busy"] boolValue], manual = [statistics[@"manual"] boolValue];
    uint64_t available = [statistics[@"bytes"] unsignedLongLongValue];
    if ([key isEqualToString:@"cache"] && statistics) {
        if ([statistics[@"phase"] isEqualToString:@"scanning"] && ![statistics[@"bytes"] unsignedLongLongValue]) { cell.detailTextLabel.text = @"正在統計快取用量…"; return; }
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ · 自動清理%@", DY778CacheFormatBytes([statistics[@"bytes"] unsignedLongLongValue]), (DY778Bool(@"cache.enabled") || (DY778Bool(@"cache.onLaunch") || DY778Bool(@"cache.onReturn"))) ? @"已開啟" : @"已關閉"];
    } else if ([key isEqualToString:@"cleanHostCache"]) {
        BOOL enabled = busy ? manual : statistics && available > 0 && !self.cacheStatisticsPending;
        cell.textLabel.text = busy && manual ? @"停止本次清理" : @"清理全部快取";
        cell.detailTextLabel.text = busy ? (manual ? @"隨時停止，已清理的空間不會回退" : @"正在檢查快取，請稍候") :
            (statistics ? (available ? @"清空快取目錄，僅保留插件配置" : @"暫無快取") : @"統計完成後即可清理");
        cell.textLabel.textColor = enabled ? (busy ? UIColor.systemRedColor : DY778Accent()) : UIColor.tertiaryLabelColor;
        cell.imageView.tintColor = cell.textLabel.textColor;
        cell.imageView.image = DY778MenuIcon(busy && manual ? @"stop.circle" : @"sparkles");
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.selectionStyle = enabled ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
        cell.accessibilityTraits = enabled ? UIAccessibilityTraitButton : UIAccessibilityTraitButton | UIAccessibilityTraitNotEnabled;
    } else if ([key isEqualToString:@"hostCacheUsage"]) {
        BOOL initial = !statistics || ([statistics[@"phase"] isEqualToString:@"scanning"] && !available);
        cell.textLabel.text = initial ? @"快取用量" : [NSString stringWithFormat:@"快取用量  %@", DY778CacheFormatBytes(available)];
        cell.detailTextLabel.text = statistics[@"status"] ?: @"正在統計…";
    } else if ([key isEqualToString:@"lastCacheClean"]) {
        NSDictionary *last = statistics[@"lastCleanup"];
        NSDate *date = last[@"date"];
        if ([date isKindOfClass:NSDate.class]) {
            NSDateFormatter *formatter = [NSDateFormatter new]; formatter.dateFormat = @"MM-dd HH:mm";
            NSString *summary = [last[@"deletedCount"] unsignedLongLongValue] ? [NSString stringWithFormat:@"釋放 %@ · %@ 個檔案", DY778CacheFormatBytes([last[@"deletedBytes"] unsignedLongLongValue]), last[@"deletedCount"]] :
                [last[@"cancelled"] boolValue] ? @"本次已停止" : [last[@"partial"] boolValue] ? @"未釋放空間 · 部分檔案未能清理" : @"無需清理 · 未發現可清理快取";
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ · %@", [formatter stringFromDate:date], summary];
        } else cell.detailTextLabel.text = @"尚未完成過清理";
    } else if ([key isEqualToString:@"cache.maxMB"]) {
        double mb = DY778Number(key);
        cell.detailTextLabel.text = mb > 0 ? [NSString stringWithFormat:@"%@ · 點擊修改", DY778CacheFormatBytes((uint64_t)(mb * 1048576))] : @"不限制 · 點擊自訂";
    }
}
- (void)updateCacheUsage {
    if (![self.page isEqualToString:@"cache"] && ![self.page isEqualToString:@"home"]) return;
    for (NSIndexPath *path in self.tableView.indexPathsForVisibleRows) [self configureCacheCell:[self.tableView cellForRowAtIndexPath:path] key:[self rowAt:path][@"key"]];
    if ([self.page isEqualToString:@"cache"]) self.navigationItem.rightBarButtonItem.enabled = !self.cacheStatisticsPending && ![self.cacheStatistics[@"busy"] boolValue];
}
- (void)cacheStatisticsChanged:(NSNotification *)notification {
    if (![self.page isEqualToString:@"cache"] && ![self.page isEqualToString:@"home"]) return;
    self.cacheStatistics = notification.userInfo;
    if ([self isCurrentPage]) {
        [self updateCacheUsage];
        if (![self.cacheStatistics[@"busy"] boolValue] && !self.tableView.dragging && !self.tableView.decelerating)
            [UIView performWithoutAnimation:^{ [self.tableView beginUpdates]; [self.tableView endUpdates]; }];
    }
}
- (void)loadCacheUsage:(BOOL)refresh {
    if (self.cacheStatisticsPending) { [self.refreshControl endRefreshing]; return; }
    self.cacheStatisticsPending = YES; [self updateCacheUsage];
    __weak typeof(self) weakSelf = self;
    void (^completion)(NSDictionary *) = ^(NSDictionary *statistics) {
        DY778SettingsViewController *self = weakSelf; if (!self) return;
        self.cacheStatistics = statistics; self.cacheStatisticsPending = NO;
        [self.refreshControl endRefreshing]; [self updateCacheUsage];
    };
    if (refresh) DY778RefreshCacheStatistics(completion); else DY778CacheStatistics(completion);
}
- (void)refreshCacheUsage { [self loadCacheUsage:YES]; }
- (void)cleanHostCache {
    if ([self.cacheStatistics[@"busy"] boolValue]) {
        if ([self.cacheStatistics[@"manual"] boolValue]) { DY778CancelHostCacheCleanup(); DY778Toast(@"正在停止本次清理"); }
        return;
    }
    uint64_t available = [self.cacheStatistics[@"bytes"] unsignedLongLongValue];
    if (self.cacheStatisticsPending || !available) return;
    NSString *message = [NSString stringWithFormat:@"目前用量 %@。將清空應用快取、臨時檔案、頁面資源、投屏快取和日誌，僅保留識別到的插件配置。清理後會重新統計，繼續使用時可能產生新快取。", DY778CacheFormatBytes(available)];
    __weak typeof(self) weakSelf = self;
    DY778Confirm(self, @"清空全部快取？", message, @"開始清理", NO, ^{
        DY778SettingsViewController *self = weakSelf; if (!self || [self.cacheStatistics[@"busy"] boolValue]) return;
        NSMutableDictionary *pending = [self.cacheStatistics mutableCopy]; pending[@"busy"] = @YES; pending[@"manual"] = @YES;
        pending[@"status"] = @"正在重新檢查可清理檔案"; self.cacheStatistics = pending; [self updateCacheUsage];
        DY778ShowToast(@"cache.manual", @"正在清理快取", YES, NO);
        DY778CleanHostCache(^(NSDictionary *result) {
            DY778SettingsViewController *self = weakSelf;
            self.cacheStatistics = result; [self updateCacheUsage];
            BOOL cancelled = [result[@"cancelled"] boolValue];
            NSString *message = [NSString stringWithFormat:@"%@ · 本次已清理 %@", cancelled ? @"已停止" : @"清理完成", DY778CacheFormatBytes([result[@"deletedBytes"] unsignedLongLongValue])];
            if (!cancelled && ![result[@"deletedCount"] unsignedLongLongValue]) message = @"快取已檢查 · 暫無需要清理的內容";
            if (!cancelled && [result[@"partial"] boolValue]) message = [NSString stringWithFormat:@"已清理 %@ · 部分檔案暫未刪除", DY778CacheFormatBytes([result[@"deletedBytes"] unsignedLongLongValue])];
            DY778ShowToast(@"cache.manual", message, NO, !cancelled);
        });
    });
}
- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)path {
    if (![self.page isEqual:@"fansCheckin"] || ![self fansCheckinScopeCurrent]) return nil;
    NSDictionary *row=[self rowAt:path];
    if (![row[@"kind"] isEqual:@"fansCheckinAnchor"]) return nil;
    NSString *uid=row[@"key"], *account=self.fansCheckinAccount;
    NSUInteger generation=self.fansCheckinGeneration;
    UIContextualAction *action=[UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"刪除" handler:^(__unused UIContextualAction *sender,__unused UIView *view,void (^done)(BOOL)) {
        if (path.section < 0 || (NSUInteger)path.section >= self.sections.count || ![self fansCheckinScopeCurrent]) { done(NO); return; }
        NSArray *oldRows=self.sections[path.section][@"rows"];
        if (path.row < 0 || (NSUInteger)path.row >= oldRows.count || ![oldRows[path.row][@"key"] isEqual:uid] || self.fansRosterTransition) { done(NO); return; }
        self.fansRosterTransition=YES;
        BOOL removed=DY778FansCheckinRemoveMember(account,generation,uid);
        if (!removed) { self.fansRosterTransition=NO; done(NO); [self refresh]; return; }

        NSMutableArray *rows=[oldRows mutableCopy]; [rows removeObjectAtIndex:path.row];
        NSMutableArray *sections=[self.sections mutableCopy]; NSMutableDictionary *section=[sections[path.section] mutableCopy];
        section[@"rows"]=rows; sections[path.section]=section; self.sections=sections;
        [tableView performBatchUpdates:^{ [tableView deleteRowsAtIndexPaths:@[path] withRowAnimation:UITableViewRowAnimationAutomatic]; }
            completion:^(__unused BOOL finished){ self.fansRosterTransition=NO; [self refresh]; }];
        done(YES);
    }];
    return [UISwipeActionsConfiguration configurationWithActions:@[action]];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES]; NSDictionary *row = [self rowAt:path];
    NSString *kind = row[@"kind"], *key = row[@"key"];
    [self.featureSearch resignFirstResponder];
    if (!DY778StyleRowEnabled(row)) return;
    if ([kind isEqual:@"relayModel"]) {
        NSString *model=row[@"title"];
        if ([self.relayEndpoint isEqual:DY778AIEndpoint(DY778String(@"aiComment.base"))] && [self.relayModels containsObject:model]) {
            DY778Set(@"aiComment.model",model);
            if (self.navigationController.viewControllers.count>1) [self.navigationController popViewControllerAnimated:YES];
            else [self refresh];
        }
        return;
    }
    if ([key isEqual:@"aiComment.balance"]) {
        if ([self.page isEqual:@"aiComment"]) [self requestRelayData];
        else DY778PresentController(self,DY778SettingsPageController(@"aiComment"));
        return;
    }
    if ([key isEqual:@"aiComment.refreshModels"]) { [self requestRelayData]; return; }
    if ([key isEqual:@"aiComment.toolbarReset"]) {
        DY778Set(@"aiComment.toolbarOrder",nil);
        DY778Set(@"aiComment.toolbarHidden",nil);
        [self refresh];
        return;
    }
    if ([kind isEqual:@"tabLabel"]) { [self editTabLabel:row]; return; }
    if ([key isEqual:@"tabLabels.refresh"]) { [self refresh]; return; }
    if ([kind isEqual:@"fansCheckinAnchor"]) {
        if (![self fansCheckinScopeCurrent]) { [self saveFansCheckinSelected:nil minutes:nil enabled:nil]; return; }
        NSMutableArray *selected = [NSMutableArray arrayWithArray:DY778FansCheckinSnapshot()[@"selected"] ?: @[]];
        if ([selected containsObject:key]) [selected removeObject:key]; else [selected addObject:key];
        [self saveFansCheckinSelected:selected minutes:nil enabled:nil]; return;
    }
    if ([key isEqual:@"fansCheckin.refreshRoster"]) { [self refreshFansCheckinRosterQuietly:NO]; return; }
    if ([key isEqual:@"fansCheckin.catchUp"]) {
        if (![self fansCheckinScopeCurrent]) { DY778ShowToast(@"fansCheckin", @"帳號已變化，請重新進入簽到設定", NO, NO); return; }
        DY778FansCheckinCatchUp(self.fansCheckinAccount, self.fansCheckinGeneration);
        return;
    }
    if ([key isEqual:@"fansCheckin.time"]) { [self editFansCheckinTime]; return; }
    if ([key isEqualToString:@"fansCheckin"]) { DY778PresentFansCheckin(self); return; }
    if ([key isEqual:@"quickSettings.reset"]) {
        NSDictionary *defaults=DY778DefaultValues();
        for (NSString *name in @[@"quickSettings.width",@"quickSettings.height",@"quickSettings.opacity",@"quickSettings.x",@"quickSettings.y"])
            DY778Set(name,defaults[name]);
        [self refresh]; return;
    }
    if ([key isEqualToString:@"quickSettings.preferences"]) { DY778PresentController(self,DY778QuickSettingsPreferencesController()); return; }
    if ([key isEqualToString:@"toast.preferences"]) { DY778PresentController(self,DY778ToastSettingsController()); return; }
    if ([key hasPrefix:@"aiComment."] && [kind isEqual:@"action"]) {
        if ([key isEqual:@"aiComment.iconReset"]) DY778SetButtonAsset(@"aiComment.icon",nil);
        else if ([key isEqual:@"aiComment.iconPhotos"] || [key isEqual:@"aiComment.iconFiles"])
            DY778ChooseButtonAsset(self,@"aiComment.icon",[key isEqual:@"aiComment.iconFiles"],^{ [self refresh]; });
        else DY778EditAICommentSetting(self,key,^{ [self refresh]; });
        return;
    }
    if ([key isEqual:@"commentSort.appearance"]) { DY778PresentCommentSortAppearanceEditor(self); return; }
    if ([key isEqual:@"cardIdentity.resetStyle"]) { for (NSString *name in @[@"backgroundColor",@"selectedColor",@"textColor",@"selectedTextColor",@"backgroundOpacity"]) { NSString *full=[@"liveTools.cardIdentity." stringByAppendingString:name]; DY778Set(full,DY778DefaultValues()[full]); } [self refresh]; return; }
    if ([key isEqual:@"playbackScale.reset"]) { for (NSString *name in @[@"right",@"nickname",@"caption"]) DY778Set([@"playbackScale." stringByAppendingString:name],@1); [self refresh]; return; }
    if ([key isEqual:@"tabLabels.reset"]) { DY778Set(@"tabLabels.rules",@{}); return; }
    if ([kind isEqualToString:@"commentSymbol"]) { [self editCommentSymbols:key.integerValue]; return; }
    if ([kind isEqualToString:@"commentPresetType"]) { DY778PresentCommentPresetTypePicker(self); return; }
    if ([key isEqual:@"liveLike.resetPace"]) { DY778Set(@"liveLike.interval",@.3); DY778Set(@"liveLike.pause",@1); DY778SuccessToast(@"已恢復推薦點讚節奏"); return; }
    if ([key isEqualToString:@"audioBoostStatus"]) { DY778ShowNotice(self,@"聲音增強狀態",DY778AudioBoostStatus()); return; }
    if ([key isEqualToString:@"editCommentSample"]) { [self editCommentSample]; return; }
    if ([key isEqualToString:@"addCommentSymbol"]) {
        [self editCommentSymbols:DY778CommentSymbolRules([DY778Preferences() objectForKey:@"comments.colorSymbols"]).count]; return;
    }
    if ([key isEqualToString:@"resetCommentSymbols"]) {
        DY778Set(@"comments.colorSymbols",DY778CommentDefaultSymbols());
        [self refresh]; DY778SuccessToast(@"已恢復六組預設藍字符號"); return;
    }
    if ([key isEqual:@"liveAnalysisAppearance"]) { DY778PresentController(self,DY778LiveAnalysisAppearanceController()); return; }
    if ([key isEqual:@"liveAnalysis"]) { DY778PresentController(self,[[DY778SettingsViewController alloc] initWithPage:@"liveAnalysis"]); return; }
    if ([key isEqual:@"liveAnalysis.getVisitor"]) {
        DY778LAAcquireCredential(self,NO); return;
    }
    if ([key isEqual:@"liveAnalysis.clearVisitor"]) {
        DY778Confirm(self,@"清除分析 ttwid？", @"只刪除直播分析的 ttwid 副本，不改變帳號登入狀態或隱身模式的設定。", @"清除",YES,^{ DY778LAClearCredential(NO); }); return;
    }
    if ([key isEqual:@"liveAnalysis.resetPosition"]) {
        for (NSString *k in @[@"liveAnalysis.entryPosition.portrait",@"liveAnalysis.entryPosition.landscape",
            @"liveAnalysis.popularityPosition.portrait",@"liveAnalysis.popularityPosition.landscape"]) [DY778Preferences() removeObjectForKey:k];
        [NSNotificationCenter.defaultCenter postNotificationName:DY778PreferencesChangedNotification object:nil userInfo:@{@"key":key}];
        DY778SuccessToast(@"已恢復直播榜單入口位置"); return;
    }
    if ([key isEqual:@"liveAnalysis.info"]) {
        DY778ShowNotice(self,@"人氣與貢獻",@"人氣按榜單提供的精度顯示。≈ 表示約數，100萬+ 表示至少 100 萬。\n\nPK 頁面按主播展示觀眾及貢獻來源，點按觀眾可查看已記錄的禮物，按累計音浪排序。禮物明細按面板標出的開始時間累計收到的訊息，斷線期間可能缺少記錄。房間貢獻和已記錄禮物會顯示各自的來源標籤。\n\n暫未收到 PK 資料時可查看線上觀眾貢獻。部分明細需要登入後查看。"); return;
    }
    if ([key isEqual:@"backup.export"]) { DY778BackupExport(self); return; }
    if ([key isEqual:@"backup.import"]) { DY778BackupImport(self); return; }
    if ([key isEqual:@"backup.clear"]) { DY778BackupClear(self); return; }
    if ([kind isEqual:@"searchExternal"]) { [self openSearchExternal:row]; return; }
    if ([kind isEqual:@"link"]) {
        NSURL *url = [NSURL URLWithString:key];
        if (![@[@"https://github.com/jijiang2333/DY778", @"https://t.me/JiJiang_778"] containsObject:key]) return;
        [UIApplication.sharedApplication openURL:url options:@{} completionHandler:^(BOOL opened) {
            if (!opened) dispatch_async(dispatch_get_main_queue(), ^{ DY778Toast(@"暫時無法開啟連結，請稍後重試"); });
        }]; return;
    }
    if ([key isEqualToString:@"radar"]) { DY778InstallRadar(); DY778RadarOpenSettings(self); return; }
    if ([key isEqualToString:@"displayStats"]) { DY778PresentController(self, DY778DisplayStatsController()); return; }
    if ([key isEqualToString:@"spark"]) { DY778PresentController(self, DY778SparkSettingsController()); return; }
    if ([key isEqualToString:@"listClear"]) { DY778PresentController(self, DY778ListClearSettingsController()); return; }
    if ([key isEqualToString:@"resetLiveClockPosition"]) { DY778ResetLiveClockPosition(); DY778SuccessToast(@"已恢復直播間時長的預設位置"); return; }
    if ([key isEqualToString:@"liveClockAppearance"]) { DY778PresentLiveClockStyle(self); return; }
    if ([key isEqualToString:@"fans.library"]) { DY778PresentController(self,DY778FansLibraryController()); return; }
    if ([key isEqualToString:@"fans.levelStyle"]) { DY778PresentFansLevelStyle(self); return; }
    if ([key isEqualToString:@"shareParser.hiddenTitles"]){DY778PresentController(self,DY778ShareTextEditorController(key));return;}
    if ([key isEqualToString:@"shareParser.endpoint"]){UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"自訂解析介面" message:@"留空停止解析普通作品；介面基址需以 url= 結尾，作品連結會自動編碼附加。" preferredStyle:UIAlertControllerStyleAlert];[alert addTextFieldWithConfigurationHandler:^(UITextField *f){f.text=DY778String(key);f.placeholder=@"https://example/api?url=";f.autocorrectionType=UITextAutocorrectionTypeNo;f.keyboardType=UIKeyboardTypeURL;}];[alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[alert addAction:[UIAlertAction actionWithTitle:@"儲存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction*a){NSString*v=[alert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];DY778Set(key,v);[self refresh];}]];[self presentViewController:alert animated:YES completion:nil];return;}
    if ([key isEqualToString:@"account.openSwitcher"]) { DY778PresentAccountSwitcher(self); return; }
    if ([key isEqualToString:@"liveEntries.resetPosition"]) { DY778ResetLiveEntryPositions(); DY778SuccessToast(@"已恢復懸浮入口位置"); return; }
    if ([kind isEqual:@"entryAppearance"]) {
        NSString *page=[@"liveEntries.appearance." stringByAppendingString:key];
        DY778PresentController(self,[[DY778SettingsViewController alloc] initWithPage:page]);
        return;
    }
    if ([key isEqual:@"liveEntries.pickIcon"] || [key isEqual:@"liveEntries.pickFile"] || [key isEqual:@"liveEntries.resetAppearance"]) {
        NSString *identifier=[self liveEntryAppearanceItem][@"key"];
        if (!identifier.length) return;
        if ([key isEqual:@"liveEntries.pickIcon"]) [self pickLiveEntryIcon:identifier];
        else if ([key isEqual:@"liveEntries.pickFile"]) [self pickLiveEntryIcon:identifier fromFiles:YES];
        else {
            self.entryIconSelection++;
            self.entryIconLoading=NO;
            NSString *old=DY778String(DY778LiveEntryIconKey(identifier));
            DY778Set(DY778LiveEntryIconKey(identifier),nil);
            DY778DiscardLiveEntryAsset(old);
            DY778Set(DY778LiveEntryTransparentKey(identifier),@NO);
            DY778Set(DY778LiveEntryHideTextKey(identifier),@NO);
            DY778Set(DY778LiveEntryScaleKey(identifier),@1);
            [self refresh];
        }
        return;
    }
    if ([key isEqualToString:@"resetLivePreviewPosition"]) { DY778ResetLivePreviewPosition(); DY778SuccessToast(@"已恢復各頁面直播卡片的預設位置"); return; }
    if ([kind isEqualToString:@"nav"]) { DY778PresentController(self, DY778SettingsPageController(key)); return; }
    if ([kind isEqualToString:@"number"]) { [self editNumber:row]; return; }
    if ([kind isEqualToString:@"choice"]) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:row[@"title"] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
        sheet.overrideUserInterfaceStyle = DY778InterfaceStyle(); sheet.view.tintColor = DY778Accent();
        NSArray *values = row[@"values"], *labels = row[@"labels"];
        __weak UIAlertController *weakSheet=sheet;
        __weak typeof(self) weakSelf=self;
        for (NSUInteger i = 0; i < values.count; i++) {
            NSString *title = [[DY778Preferences() objectForKey:key] isEqual:values[i]] ? [labels[i] stringByAppendingString:@"  ✓"] : labels[i];
            [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                if (!DY778StyleRowEnabled(row)) return;
                if ([key isEqual:@"playback.audioBoost"] && [values[i] integerValue]==-1) {
                    DY778AfterAlertDismissal(weakSheet, ^{
                        typeof(self) page=weakSelf;
                        if (page.viewIfLoaded.window && !page.presentedViewController &&
                            (!page.navigationController || page.navigationController.visibleViewController==page))
                            [page editNumber:row];
                    });
                } else DY778Set(key,values[i]);
            }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        sheet.popoverPresentationController.sourceView = [tableView cellForRowAtIndexPath:path];
        sheet.popoverPresentationController.sourceRect = [tableView cellForRowAtIndexPath:path].bounds;
        [self presentViewController:sheet animated:YES completion:nil]; return;
    }
    if ([kind isEqualToString:@"color"]) {
        self.colorKey = key; UIColorPickerViewController *picker = [UIColorPickerViewController new];
        picker.supportsAlpha = NO; picker.selectedColor = DY778ColorFromHex(DY778String(key), DY778Accent()); picker.delegate = self;
        picker.title = row[@"title"]; picker.overrideUserInterfaceStyle = DY778InterfaceStyle();
        [self presentViewController:picker animated:YES completion:nil]; return;
    }
    if ([key isEqualToString:@"editArchive"]) { DY778PresentEditHistory(self, nil, nil); return; }
    if ([key isEqualToString:@"clearEdits"]) { DY778Confirm(self, @"清空目前帳號的編輯歷史？", @"將刪除原文和全部已留存編輯版本，無法恢復。", @"清空歷史", YES, ^{ DY778ClearEditHistory(); }); return; }
    if ([key isEqualToString:@"archive"]) { DY778PresentRecallArchive(self, nil); return; }
    if ([@[@"recall.badgeText", @"edit.badgeText"] containsObject:key]) { [self editMarker:key]; return; }
    if ([key isEqualToString:@"customPlaybackRate"]) { [self editPlaybackRate:@"playback.longPressRate"]; return; }
    if ([key isEqualToString:@"customDefaultPlaybackRate"]) { [self editPlaybackRate:@"playback.defaultRate"]; return; }
    if ([key isEqualToString:@"customCacheHours"]) { [self editNumber:DY778Row(@"自訂小時數", @"", @"number", @"cache.maxAgeHours", @"clock")]; return; }
    if ([key isEqualToString:@"cleanHostCache"]) { [self cleanHostCache]; return; }
    if ([key isEqualToString:@"luckyHistory"]) { DY778PresentLuckyHistory(self); return; }
    if ([key isEqualToString:@"redEnvelopeHistory"]) { DY778PresentRedEnvelopeHistory(self); return; }
    if ([key isEqualToString:@"superLuckyHistory"]) { DY778PresentSuperLuckyHistory(self); return; }
    if ([key isEqualToString:@"resetSuperLuckyPosition"]) {
        for (NSString *positionKey in @[@"superLucky.entryPosition.portrait", @"superLucky.entryPosition.landscape"])
            [DY778Preferences() removeObjectForKey:positionKey];
        [NSNotificationCenter.defaultCenter postNotificationName:DY778PreferencesChangedNotification object:nil userInfo:@{@"key": @"superLucky.entryPosition"}];
        DY778SuccessToast(@"已恢復超級福袋入口位置"); return;
    }
    if ([key isEqualToString:@"resetRedEnvelopePosition"]) {
        for (NSString *positionKey in @[@"redEnvelope.entryPosition.portrait", @"redEnvelope.entryPosition.landscape", @"redEnvelope.cardX", @"redEnvelope.cardY"])
            [DY778Preferences() removeObjectForKey:positionKey];
        [NSNotificationCenter.defaultCenter postNotificationName:DY778PreferencesChangedNotification object:nil userInfo:@{@"key": @"redEnvelope.entryPosition"}];
        DY778SuccessToast(@"已恢復紅包懸浮入口的預設位置"); return;
    }
    if ([key isEqualToString:@"notificationStatus"]) { DY778ShowRecallNotificationStatus(self); return; }
    if ([key isEqualToString:@"storageStats"]) {
        __weak typeof(self) weakSelf = self;
        DY778RecallStorageStatistics(^(NSDictionary *statistics) {
            if (!weakSelf.view.window) return;
            if (![statistics[@"account"] isEqual:DY778CurrentAccountID()]) return;
            DY778ShowNotice(weakSelf, @"目前帳號的撤回記錄", [NSString stringWithFormat:@"已撤回記錄：%@ 條\n涉及會話：%@ 個", statistics[@"records"], statistics[@"conversations"]]);
        }); return;
    }
    if ([key isEqualToString:@"clearArchive"]) {
        DY778Confirm(self, @"清空目前帳號的訊息記錄？", @"已儲存的撤回記錄將被刪除。其他帳號的記錄不會受到影響。此操作無法恢復。", @"清空記錄", YES, ^{
            DY778ClearRecallArchive(); [self refresh];
        }); return;
    }
    if ([key isEqualToString:@"customFormat"]) { [self editFormat]; return; }
    if ([key isEqualToString:@"editGuestTTWID"]) { [self editGuestTTWID]; return; }
    if ([key isEqualToString:@"fetchGuestTTWID"]) { DY778PresentGuestBrowser(self); return; }
    if ([key isEqualToString:@"liveCardAppearance"]) { DY778PresentLiveAppearanceEditor(self); return; }
    if ([key isEqualToString:@"usageNotice"]) { DY778PresentUsageNotice(self, nil); return; }
    if ([key isEqualToString:@"help"]) { DY778PresentHelp(self); return; }
    if ([key isEqualToString:@"reset"]) DY778Confirm(self, @"恢復預設設定？", @"各項增強功能將關閉，樣式恢復預設。已儲存的撤回記錄和編輯歷史繼續保留。", @"恢復預設", YES, ^{
        DY778ResetSettings(); DY778SuccessToast(@"已恢復預設設定");
    });
}
- (void)colorPickerViewControllerDidSelectColor:(UIColorPickerViewController *)viewController {
    CGFloat r, g, b, a;
    if (![viewController.selectedColor getRed:&r green:&g blue:&b alpha:&a]) return;
    NSString *hex = [NSString stringWithFormat:@"#%02X%02X%02X", (int)round(r*255), (int)round(g*255), (int)round(b*255)];
    DY778Set(self.colorKey, hex);
}
- (void)colorPickerViewControllerDidFinish:(UIColorPickerViewController *)viewController { [self refresh]; }
- (void)editFormat {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"自訂時間格式" message:@"" preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle = DY778InterfaceStyle(); alert.view.tintColor = DY778Accent(); self.formatAlert = alert;
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = DY778String(@"time.format"); field.placeholder = @"HH:mm:ss"; field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone; field.clearButtonMode = UITextFieldViewModeWhileEditing;
        field.accessibilityLabel = @"時間格式";
        [field addTarget:self action:@selector(formatChanged:) forControlEvents:UIControlEventEditingChanged];
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"儲存" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSString *format = weakSelf.formatAlert.textFields.firstObject.text;
        if (format.length && format.length <= 64) DY778Set(@"time.format", format);
    }]];
    [self formatChanged:alert.textFields.firstObject];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)formatChanged:(UITextField *)field {
    NSString *format = field.text ?: @""; BOOL valid = format.length > 0 && format.length <= 64;
    NSString *sample = @"請輸入 1–64 個字元";
    if (valid) {
        @try {
            NSDateFormatter *formatter = [NSDateFormatter new]; formatter.locale = [NSLocale localeWithLocaleIdentifier:@"zh_CN"];
            formatter.dateFormat = format; sample = [formatter stringFromDate:NSDate.date] ?: @""; valid = sample.length > 0 && sample.length < 160;
        } @catch (__unused NSException *exception) { valid = NO; sample = @"暫不支援這個格式"; }
    }
    self.formatAlert.message = [NSString stringWithFormat:@"預覽：%@\nHH = 小時 · mm = 分鐘 · ss = 秒\nMM = 月份 · dd = 日期", sample];
    self.formatAlert.actions.lastObject.enabled = valid;
}
@end
UIViewController *DY778SettingsController(void) { return [[DY778SettingsViewController alloc] initWithPage:@"home"]; }
@interface DY778CommentToolbarEditor : DY778SettingsViewController
@end
@implementation DY778CommentToolbarEditor
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.allowsSelectionDuringEditing=YES;
    [self.tableView setEditing:YES animated:NO];
}
- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)path {
    return path.section<2;
}
- (UITableViewCellEditingStyle)tableView:(UITableView *)tableView editingStyleForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section==0) return UITableViewCellEditingStyleDelete;
    if (path.section==1) return UITableViewCellEditingStyleInsert;
    return UITableViewCellEditingStyleNone;
}
- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)path {
    NSString *item=[self rowAt:path][@"key"];
    NSMutableArray *hidden=[DY778CommentToolbarHidden() mutableCopy];
    if (path.section==0 && style==UITableViewCellEditingStyleDelete && ![hidden containsObject:item]) [hidden addObject:item];
    else if (path.section==1 && style==UITableViewCellEditingStyleInsert) [hidden removeObject:item];
    else return;
    DY778Set(@"aiComment.toolbarHidden",hidden);
    [self refresh];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    if (path.section<2) {
        [self tableView:tableView commitEditingStyle:[self tableView:tableView editingStyleForRowAtIndexPath:path] forRowAtIndexPath:path];
    } else [super tableView:tableView didSelectRowAtIndexPath:path];
}
- (BOOL)tableView:(UITableView *)tableView canMoveRowAtIndexPath:(NSIndexPath *)path {
    return path.section==0;
}
- (NSIndexPath *)tableView:(UITableView *)tableView targetIndexPathForMoveFromRowAtIndexPath:(NSIndexPath *)source toProposedIndexPath:(NSIndexPath *)target {
    if (target.section==0) return target;
    return [NSIndexPath indexPathForRow:MAX(0,[tableView numberOfRowsInSection:0]-1) inSection:0];
}
- (void)tableView:(UITableView *)tableView moveRowAtIndexPath:(NSIndexPath *)source toIndexPath:(NSIndexPath *)target {
    if (source.section!=0 || target.section!=0 || source.row==target.row) return;
    NSArray *rows=self.sections.firstObject[@"rows"];
    NSMutableArray *order=[DY778CommentToolbarOrder() mutableCopy];
    NSArray *hidden=DY778CommentToolbarHidden();
    NSMutableArray *visible=[order mutableCopy];
    [visible removeObjectsInArray:hidden];
    if (![visible isEqualToArray:[rows valueForKey:@"key"]] || (NSUInteger)source.row>=visible.count || (NSUInteger)target.row>=visible.count) {
        [self refresh];
        return;
    }
    NSString *item=visible[source.row];
    [visible removeObjectAtIndex:source.row];
    [visible insertObject:item atIndex:target.row];
    NSUInteger next=0;
    for (NSUInteger index=0; index<order.count; index++) {
        if (![hidden containsObject:order[index]]) order[index]=visible[next++];
    }
    DY778Set(@"aiComment.toolbarOrder",order);
    [self buildSections];
}
@end

UIViewController *DY778SettingsPageController(NSString *page) {
    if ([page isEqual:@"aiComment.toolbar"]) return [[DY778CommentToolbarEditor alloc] initWithPage:page];
    return [[DY778SettingsViewController alloc] initWithPage:page ?: @"home"];
}

static UIImage *DY778EntryIcon(void) {
    static UIImage *icon; static dispatch_once_t once;
    dispatch_once(&once, ^{
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(24, 24)];
        icon = [[renderer imageWithActions:^(__unused UIGraphicsImageRendererContext *context) {
            [UIColor.blackColor setStroke];
            UIBezierPath *outline = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(2, 2, 20, 20) cornerRadius:5]; outline.lineWidth = 1.6; [outline stroke];
            for (NSUInteger i = 0; i < 3; i++) {
                CGFloat y = 7 + i * 5, x = i == 1 ? 15 : 9;
                UIBezierPath *line = [UIBezierPath bezierPath]; line.lineWidth = 1.5; line.lineCapStyle = kCGLineCapRound;
                [line moveToPoint:CGPointMake(6, y)]; [line addLineToPoint:CGPointMake(x - 2, y)];
                [line moveToPoint:CGPointMake(x + 2, y)]; [line addLineToPoint:CGPointMake(18, y)]; [line stroke];
                UIBezierPath *knob = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(x - 2, y - 2, 4, 4)]; knob.lineWidth = 1.5; [knob stroke];
            }
        }] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    }); return icon;
}
static void (*DY778OriginalSettingIconUpdate)(id, SEL);
static void DY778SettingIconUpdate(id cell, SEL selector) {
    DY778OriginalSettingIconUpdate(cell, selector);
    if (![DY778Read(DY778Read(cell, @"itemModel"), @"identifier") isEqual:@"DY778.Settings"]) return;
    UIImageView *view = DY778Read(cell, @"iconImageView");
    if ([view isKindOfClass:UIImageView.class]) {
        view.image = DY778EntryIcon(); view.hidden = NO; view.alpha = 1; view.contentMode = UIViewContentModeScaleAspectFit;
        UILabel *title = DY778Read(cell, @"titleLabel");
        UITraitCollection *traits = [cell traitCollection];
        UIColor *textColor = [title isKindOfClass:UILabel.class] ? [title.textColor resolvedColorWithTraitCollection:traits] : [UIColor.labelColor resolvedColorWithTraitCollection:traits];
        CGFloat r=0,g=0,b=0,a=1; [textColor getRed:&r green:&g blue:&b alpha:&a];
        view.tintColor = r * .2126 + g * .7152 + b * .0722 > .5 ? UIColor.whiteColor : UIColor.blackColor;
    }
}
static IMP DY778OriginalSections;
static id DY778SettingsSections(id owner, SEL selector) {
    id value = ((id (*)(id, SEL))DY778OriginalSections)(owner, selector);
    if (![value isKindOfClass:NSArray.class]) return value;
    BOOL hasAccountSection = NO;
    for (id section in value) {
        if ([DY778Read(section, @"sectionHeaderTitle") isEqual:@"账号"]) hasAccountSection = YES;
        id items = DY778Read(section, @"itemArray"); if (![items isKindOfClass:NSArray.class]) continue;
        for (id item in items) if ([DY778Read(item, @"identifier") isEqual:@"DY778.Settings"]) return DY778StorageSections(owner,value);
    }
    Class settings = NSClassFromString(@"AWESettingsTableViewController");
    id controller = DY778Read(owner, @"controllerDelegate");
    if (!DY778SettingsIsMainPage(hasAccountSection, settings && [controller isKindOfClass:settings],
                                [DY778Read(controller, @"onSearchStatus") boolValue])) return value;
    Class itemClass = NSClassFromString(@"AWESettingItemModel"), sectionClass = NSClassFromString(@"AWESettingSectionModel");
    if (!itemClass || !sectionClass) return value;
    id item = [itemClass new]; __weak id weakOwner = owner;
    BOOL valid = DY778Write(item, @"identifier", @"DY778.Settings");
    valid &= DY778Write(item, @"title", @"DY778");
    DY778Write(item, @"detail", DY778Version);
    valid &= DY778Write(item, @"cellType", @26); valid &= DY778Write(item, @"isEnable", @YES);
    valid &= DY778Write(item, @"cellTappedBlock", ^{
        UIViewController *top = DY778TopController();
        if ([top isKindOfClass:DY778SettingsViewController.class]) return;
        id delegate = DY778Read(weakOwner, @"controllerDelegate");
        UIViewController *source = [delegate isKindOfClass:UIViewController.class] ? delegate : nil;
        if (!source.isViewLoaded || !source.view.window) source = top;
        DY778PresentController(source, DY778SettingsController());
    });
    DY778Write(item, @"type", @0); DY778Write(item, @"colorStyle", @2);
    UIImage *entryIcon = DY778EntryIcon();
    if (entryIcon) { DY778Write(item, @"specificIconImage", entryIcon); DY778Write(item, @"svgIconImageName", nil); }
    id section = [sectionClass new]; valid &= DY778Write(section, @"itemArray", @[item]);
    DY778Write(section, @"sectionHeaderHeight", @16); DY778Write(section, @"type", @0);
    if (!valid) return value;
    NSMutableArray *result = [value mutableCopy]; [result insertObject:section atIndex:0]; return DY778StorageSections(owner,result);
}
void DY778InstallSettingsHook(void) {
    if (!DY778OriginalSettingIconUpdate) {
        Class cell = NSClassFromString(@"AWESettingsTableViewCell"); SEL update = NSSelectorFromString(@"updateSubviews");
        Method method = class_getInstanceMethod(cell, update); char result[8] = {0}; if (method) method_getReturnType(method, result, sizeof(result));
        DY778RecordHook(@"設定頁 · 黑白入口圖示", method && method_getNumberOfArguments(method) == 2 && result[0] == 'v' && DY778Hook(cell, update, (IMP)DY778SettingIconUpdate, (IMP *)&DY778OriginalSettingIconUpdate));
    }
    static BOOL installed; if (installed) return;
    Class cls = NSClassFromString(@"AWESettingsViewModel"); SEL selector = NSSelectorFromString(@"sectionDataArray");
    Method method = class_getInstanceMethod(cls, selector);
    if (method) {
        NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)];
        if (signature.numberOfArguments == 2 && signature.methodReturnType[0] == '@')
            installed = DY778Hook(cls, selector, (IMP)DY778SettingsSections, &DY778OriginalSections);
    }
    DY778RecordHook(@"設定頁 · DY778入口", installed);
}
