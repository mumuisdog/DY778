// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778CommentStyleEditor.h"
#import "DY778CommentColor.h"
#import "DY778Core.h"

static NSAttributedString *DY778CommentRenderPlan(NSDictionary *plan) {
    NSMutableAttributedString *preview=[[NSMutableAttributedString alloc] initWithString:plan[@"text"]
        attributes:@{NSForegroundColorAttributeName:UIColor.labelColor}];
    NSArray *segments=plan[@"segments"];

    for (NSDictionary *segment in segments.reverseObjectEnumerator) {
        NSRange range=[segment[@"range"] rangeValue];
        if (NSMaxRange(range)>preview.length) continue;
        NSInteger type=[segment[@"type"] integerValue];
        [preview addAttribute:NSForegroundColorAttributeName value:UIColor.systemBlueColor range:range];
        NSDictionary *style=DY778CommentStyleForType(type);
        if ([style[@"textOnly"] boolValue]) continue;
        UIImage *icon=DY778MenuIcon(style[@"icon"]);
        if (!icon) continue;
        NSTextAttachment *attachment=[NSTextAttachment new];
        attachment.image=[icon imageWithTintColor:UIColor.systemBlueColor renderingMode:UIImageRenderingModeAlwaysOriginal];
        attachment.bounds=CGRectMake(0,-3,19,19);
        [preview insertAttributedString:[NSAttributedString attributedStringWithAttachment:attachment]
            atIndex:type==14 ? NSMaxRange(range) : range.location];
    }
    return preview;
}

NSAttributedString *DY778CommentStylePreview(NSString *sample, NSArray *rules, BOOL enabled) {
    NSDictionary *plan=enabled ? DY778CommentSymbolPreview(sample,rules) : @{@"text":sample ?: @"",@"segments":@[]};
    return DY778CommentRenderPlan(plan);
}

NSAttributedString *DY778CommentPresetStylePreview(NSString *sample, NSInteger type, NSString *pattern) {
    return DY778CommentRenderPlan(DY778CommentPresetPreview(sample,type,pattern));
}

@interface DY778CommentPresetTypePicker : UITableViewController
@end
@implementation DY778CommentPresetTypePicker
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
- (void)viewDidLoad {
    [super viewDidLoad]; self.title=@"選擇藍字標識"; DY778StyleController(self);
    self.tableView.rowHeight=UITableViewAutomaticDimension; self.tableView.estimatedRowHeight=72;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 1; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return DY778CommentStyles().count; }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return @"點擊後立即儲存。評論和回覆直接按所選標識與排列傳送，無需新增符號。圖示為樣式示意，最終顯示以抖音為準。";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    NSDictionary *style=DY778CommentStyles()[path.row];
    cell.backgroundColor=DY778CardBackground(); cell.tintColor=DY778Accent();
    cell.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    cell.detailTextLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    cell.textLabel.adjustsFontForContentSizeCategory=YES; cell.detailTextLabel.adjustsFontForContentSizeCategory=YES;
    cell.textLabel.numberOfLines=0; cell.detailTextLabel.numberOfLines=0;
    cell.textLabel.text=style[@"name"]; cell.detailTextLabel.text=style[@"hint"];
    cell.detailTextLabel.textColor=UIColor.secondaryLabelColor;
    cell.imageView.image=DY778MenuIcon(style[@"icon"]); cell.imageView.tintColor=UIColor.systemBlueColor;
    cell.accessoryType=[style[@"type"] isEqual:[DY778Preferences() objectForKey:@"comments.presetType"]] ?
        UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    cell.accessibilityLabel=[NSString stringWithFormat:@"%@，%@",style[@"name"],style[@"hint"]];
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (![DY778String(@"comments.publishColor") isEqual:@"preset"]) {
        DY778Toast(@"請先選擇預設藍字"); return;
    }
    NSArray *styles=DY778CommentStyles();
    if (path.section!=0 || (NSUInteger)path.row>=styles.count) return;
    DY778Set(@"comments.presetType",styles[path.row][@"type"]);
    if (self.navigationController.viewControllers.count>1) [self.navigationController popViewControllerAnimated:YES];
    else [self dismissViewControllerAnimated:YES completion:nil];
}
@end

void DY778PresentCommentPresetTypePicker(UIViewController *source) {
    if (![DY778String(@"comments.publishColor") isEqual:@"preset"]) return;
    DY778PresentController(source,[DY778CommentPresetTypePicker new]);
}

@interface DY778CommentSymbolEditor : UITableViewController
@property(nonatomic,copy) NSArray *originalRules;
@property(nonatomic,strong) NSMutableArray *draft;
@property(nonatomic) NSUInteger index;
@property(nonatomic,weak) UIAlertController *symbolAlert;
@end

@implementation DY778CommentSymbolEditor
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"藍字符號與標識";
    DY778StyleController(self);
    self.tableView.rowHeight=UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight=66;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"儲存" style:UIBarButtonItemStyleDone
        target:self action:@selector(save)];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section==2 ? DY778CommentStyles().count : 1;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @[@"效果預覽",@"標記符號",@"選擇藍字標識"][section];
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section==1) return @"輸入時用左右符號包住文字。支援與其他組混用；巢狀或未閉合符號保留原文。";
    if (section==2) return @"選擇後點右上角儲存。圖示用於區分樣式，實際發布顯示以抖音為準。";
    return nil;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.backgroundColor=DY778CardBackground(); cell.tintColor=DY778Accent();
    cell.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    cell.detailTextLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    cell.textLabel.adjustsFontForContentSizeCategory=YES;
    cell.detailTextLabel.adjustsFontForContentSizeCategory=YES;
    cell.textLabel.numberOfLines=0; cell.detailTextLabel.numberOfLines=0;
    cell.detailTextLabel.textColor=UIColor.secondaryLabelColor;
    NSDictionary *rule=self.draft[self.index];
    NSDictionary *style=DY778CommentStyleForType([rule[@"type"] integerValue]);
    if (path.section==0) {
        NSString *sample=[NSString stringWithFormat:@"%@你好呀%@",rule[@"open"],rule[@"close"]];
        cell.textLabel.attributedText=DY778CommentStylePreview(sample,self.draft,YES);
        cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · 輸入 %@",style[@"name"],sample];
        cell.selectionStyle=UITableViewCellSelectionStyleNone;
        cell.accessibilityLabel=[NSString stringWithFormat:@"%@，%@，你好呀",style[@"name"],style[@"hint"]];
    } else if (path.section==1) {
        cell.textLabel.text=[NSString stringWithFormat:@"%@文字%@",rule[@"open"],rule[@"close"]];
        cell.detailTextLabel.text=@"點擊修改左右符號";
        cell.imageView.image=DY778MenuIcon(@"textformat");
        cell.imageView.tintColor=DY778Accent();
        cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    } else {
        NSDictionary *choice=DY778CommentStyles()[path.row];
        cell.textLabel.text=choice[@"name"]; cell.detailTextLabel.text=choice[@"hint"];
        cell.imageView.image=DY778MenuIcon(choice[@"icon"]); cell.imageView.tintColor=UIColor.systemBlueColor;
        cell.accessoryType=[choice[@"type"] isEqual:rule[@"type"]] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        cell.accessibilityLabel=[NSString stringWithFormat:@"%@，%@",choice[@"name"],choice[@"hint"]];
    }
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (path.section==1) { [self editMarkers]; return; }
    if (path.section!=2 || (NSUInteger)path.row>=DY778CommentStyles().count) return;
    NSMutableDictionary *rule=[self.draft[self.index] mutableCopy];
    rule[@"type"]=DY778CommentStyles()[path.row][@"type"];
    self.draft[self.index]=rule;
    [self.tableView reloadData];
}
- (NSArray *)markerDraft {
    if (!self.symbolAlert || self.symbolAlert.textFields.count!=2 || self.index>=self.draft.count) return nil;
    NSMutableArray *rules=[self.draft mutableCopy];
    NSMutableDictionary *rule=[rules[self.index] mutableCopy];
    rule[@"open"]=self.symbolAlert.textFields[0].text ?: @"";
    rule[@"close"]=self.symbolAlert.textFields[1].text ?: @"";
    rules[self.index]=rule;
    return rules;
}
- (void)markersChanged:(UITextField *)field {
    NSArray *rules=[self markerDraft];
    NSString *problem=DY778CommentSymbolValidation(rules);
    self.symbolAlert.actions.lastObject.enabled=problem==nil;
    self.symbolAlert.message=problem ?: @"左右符號可以相同，例如 B文字B。不能與其他組起始符號相同或互為前綴。";
}
- (void)editMarkers {
    NSDictionary *rule=self.draft[self.index];
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"修改標記符號" message:nil preferredStyle:UIAlertControllerStyleAlert];
    alert.overrideUserInterfaceStyle=DY778InterfaceStyle(); alert.view.tintColor=DY778Accent(); self.symbolAlert=alert;
    for (NSString *key in @[@"open",@"close"]) [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text=rule[key]; field.placeholder=[key isEqual:@"open"] ? @"起始符號" : @"結束符號";
        field.accessibilityLabel=field.placeholder;
        field.autocorrectionType=UITextAutocorrectionTypeNo; field.autocapitalizationType=UITextAutocapitalizationTypeNone;
        field.smartQuotesType=UITextSmartQuotesTypeNo; field.smartDashesType=UITextSmartDashesTypeNo;
        [field addTarget:self action:@selector(markersChanged:) forControlEvents:UIControlEventEditingChanged];
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf=self;
    [alert addAction:[UIAlertAction actionWithTitle:@"確定" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        NSArray *rules=[weakSelf markerDraft];
        if (DY778CommentSymbolValidation(rules)) return;
        weakSelf.draft=[rules mutableCopy]; [weakSelf.tableView reloadData];
    }]];
    [self markersChanged:nil]; [self presentViewController:alert animated:YES completion:nil];
}
- (void)save {
    NSString *problem=DY778CommentSymbolValidation(self.draft);
    if (problem) { DY778Toast(problem); return; }
    if (![DY778String(@"comments.publishColor") isEqual:@"symbols"]) {
        DY778Toast(@"請先開啟符號標記藍字"); return;
    }
    NSArray *current=DY778CommentSymbolRules([DY778Preferences() objectForKey:@"comments.colorSymbols"]);
    if (![current isEqualToArray:self.originalRules]) {
        DY778ShowNotice(self,@"符號設定已更新",@"請返回評論設定後重新開啟，避免覆蓋剛儲存的修改。"); return;
    }
    DY778Set(@"comments.colorSymbols",[self.draft copy]);
    if (self.navigationController.viewControllers.count>1)
        [self.navigationController popViewControllerAnimated:YES];
    else [self dismissViewControllerAnimated:YES completion:nil];
}
@end

void DY778PresentCommentSymbolEditor(UIViewController *source, NSUInteger index) {
    NSArray *rules=DY778CommentSymbolRules([DY778Preferences() objectForKey:@"comments.colorSymbols"]);
    if (index>rules.count || index>=8) return;
    DY778CommentSymbolEditor *editor=[DY778CommentSymbolEditor new];
    editor.originalRules=rules; editor.draft=[rules mutableCopy]; editor.index=index;
    if (index==rules.count) {
        NSDictionary *rule=DY778CommentSuggestedSymbolRule(rules);
        if (!rule) { DY778Toast(@"請先調整已有符號，避免新組與它們重疊"); return; }
        [editor.draft addObject:rule];
    }
    DY778PresentController(source,editor);
}

#pragma mark - Comment sorting button appearance (iOS 14+)
#import "DY778CommentSortAppearance.h"
#import "DY778ButtonAsset.h"
#import "DY778LiveEntryAsset.h"
#import <PhotosUI/PhotosUI.h>
#import <dlfcn.h>

#import "DY778CommentIconCrop.h"
typedef NS_ENUM(NSInteger, DY778SortIconRow) {
    DY778SortIconPhotos, DY778SortIconFiles, DY778SortIconCrop, DY778SortIconBackground, DY778SortIconReset
};
@interface DY778CommentSortAppearanceEditor : UITableViewController <PHPickerViewControllerDelegate>
@property(nonatomic) NSUInteger selectionGeneration;
@property(nonatomic) UIUserInterfaceStyle selectingStyle;
@property(nonatomic) BOOL loading;
@end
@implementation DY778CommentSortAppearanceEditor
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
- (void)viewDidLoad { [super viewDidLoad]; self.title=@"排序按鈕外觀"; DY778StyleController(self); }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section<2 ? 5 : 1; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return section==0?@"淺色模式":section==1?@"深色模式":@"全部外觀"; }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return section<2 ? @"原圖匯入保留透明像素和 GIF、APNG 動畫。需要調整靜態圖時可選裁剪。" : @"深淺色配置分別儲存，隨目前主題切換。取消選圖或裁剪會保留原設定。";
}
- (UIUserInterfaceStyle)styleForSection:(NSInteger)section { return section==1?UIUserInterfaceStyleDark:UIUserInterfaceStyleLight; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.textLabel.textColor=UIColor.labelColor; cell.backgroundColor=DY778CardBackground(); cell.detailTextLabel.numberOfLines=0;
    UIUserInterfaceStyle style=[self styleForSection:indexPath.section];
    if (indexPath.section==2) { cell.textLabel.text=@"全部恢復預設"; cell.detailTextLabel.text=@"恢復淺色和深色的圖示與背景"; }
    else if (indexPath.row==DY778SortIconCrop) {
        cell.textLabel.text=self.loading&&self.selectingStyle==style ? @"正在讀取圖片…" : @"選擇圖片並裁剪";
        cell.detailTextLabel.text=@"拖動定位 · 雙指縮放 · 圓形 / 方形";
        UIImage *icon=DY778CommentSortIconForStyle(style);
        UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat]; format.opaque=NO;
        cell.imageView.image=[[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(40,40) format:format] imageWithActions:^(__unused UIGraphicsImageRendererContext *c){
            CGFloat scale=MIN(40/MAX(1,icon.size.width),40/MAX(1,icon.size.height));
            CGSize size=CGSizeMake(icon.size.width*scale,icon.size.height*scale);
            [icon drawInRect:CGRectMake((40-size.width)/2,(40-size.height)/2,size.width,size.height)];
        }];
        cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    } else if (indexPath.row==DY778SortIconBackground) {
        cell.textLabel.text=@"透明背景"; UISwitch *control=[UISwitch new]; control.tag=style;
        control.on=DY778CommentSortTransparentForStyle(style); [control addTarget:self action:@selector(toggleBackground:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView=control; cell.selectionStyle=UITableViewCellSelectionStyleNone;
    } else if (indexPath.row==DY778SortIconPhotos || indexPath.row==DY778SortIconFiles) {
        cell.textLabel.text=indexPath.row==DY778SortIconPhotos ? @"從相簿匯入原圖" : @"從檔案匯入原圖";
        cell.detailTextLabel.text=@"透明 PNG、GIF、APNG";
        NSString *token=DY778String(DY778SortButtonAssetKey(style));
        if (indexPath.row==DY778SortIconPhotos && DY778IsLiveEntryAsset(token)) {
            DY778LiveEntryImageView *preview=[[DY778LiveEntryImageView alloc] initWithFrame:CGRectMake(0,0,36,36)];
            cell.accessoryView=preview;
            DY778LoadLiveEntryAsset(token,^(UIImage *image){ preview.image=image; });
        }
    } else { cell.textLabel.text=indexPath.section==1?@"僅恢復深色預設":@"僅恢復淺色預設"; cell.detailTextLabel.text=@"恢復本模式的圖示與背景，保留另一模式"; }
    return cell;
}
- (void)toggleBackground:(UISwitch *)control { DY778CommentSortSetTransparentForStyle(control.on,(UIUserInterfaceStyle)control.tag); }
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section==2 || indexPath.row==DY778SortIconReset) {
        self.selectionGeneration++; self.loading=NO;
        for (NSNumber *theme in @[@(UIUserInterfaceStyleLight),@(UIUserInterfaceStyleDark)])
            if (indexPath.section==2 || theme.integerValue==[self styleForSection:indexPath.section])
                DY778SetButtonAsset(DY778SortButtonAssetKey(theme.integerValue),nil);
        if (indexPath.section==2) DY778CommentSortResetAllAppearance(); else DY778CommentSortResetAppearanceForStyle([self styleForSection:indexPath.section]);
        [self.tableView reloadData]; return;
    }
    if (indexPath.row==DY778SortIconFiles || indexPath.row==DY778SortIconPhotos) {
        self.selectionGeneration++;
        self.loading=NO;
        NSString *key=DY778SortButtonAssetKey([self styleForSection:indexPath.section]);
        UIUserInterfaceStyle chosen=[self styleForSection:indexPath.section];
        DY778ChooseButtonAsset(self,key,indexPath.row==DY778SortIconFiles,^{ DY778CommentSortSetTransparentForStyle(YES,chosen); [self.tableView reloadData]; });
        return;
    }
    if (indexPath.row!=DY778SortIconCrop || self.loading || self.presentedViewController) return;
    static void *framework; if (!framework) framework=dlopen("/System/Library/Frameworks/PhotosUI.framework/PhotosUI",RTLD_LAZY|RTLD_LOCAL);
    Class configClass=NSClassFromString(@"PHPickerConfiguration"), pickerClass=NSClassFromString(@"PHPickerViewController"),filterClass=NSClassFromString(@"PHPickerFilter");
    if (!framework || !configClass || !pickerClass || !filterClass) { DY778Toast(@"系統照片選擇器暫不可用"); return; }
    self.selectingStyle=[self styleForSection:indexPath.section];
    PHPickerConfiguration *configuration=[[configClass alloc] init]; configuration.selectionLimit=1; configuration.filter=[filterClass imagesFilter];
    configuration.preferredAssetRepresentationMode=PHPickerConfigurationAssetRepresentationModeCurrent;
    PHPickerViewController *picker=[[pickerClass alloc] initWithConfiguration:configuration]; picker.delegate=self; [self presentViewController:picker animated:YES completion:nil];
}
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    NSUInteger generation=++self.selectionGeneration; UIUserInterfaceStyle style=self.selectingStyle;
    NSItemProvider *provider=results.firstObject.itemProvider;
    __weak typeof(self) weak=self;
    [picker dismissViewControllerAnimated:YES completion:^{
        typeof(self) owner=weak; if (!owner || !provider || generation!=owner.selectionGeneration) return;
        [owner loadProvider:provider style:style generation:generation];
    }];
}
- (void)loadProvider:(NSItemProvider *)provider style:(UIUserInterfaceStyle)style generation:(NSUInteger)generation {
    NSString *type=[provider hasItemConformingToTypeIdentifier:@"public.png"] ? @"public.png" : @"public.image";
    if (![provider hasItemConformingToTypeIdentifier:type]) { DY778Toast(@"請選擇可讀取的圖片"); return; }
    self.loading=YES; [self.tableView reloadData]; __weak typeof(self) weak=self;
    [provider loadFileRepresentationForTypeIdentifier:type completionHandler:^(NSURL *url,NSError *readError) {
        NSNumber *size=nil; if (url.isFileURL) [url getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
        NSData *data=nil;
        if (!readError && size.unsignedLongLongValue>0 && size.unsignedLongLongValue<=12*1024*1024)
            data=[NSData dataWithContentsOfURL:url options:0 error:nil];
        UIImage *image=data ? DY778CommentSortDecodeCropSource(data) : nil;
        dispatch_async(dispatch_get_main_queue(),^{
            typeof(self) strong=weak; if (!strong || generation!=strong.selectionGeneration) return;
            strong.loading=NO; [strong.tableView reloadData];
            if (!image) { DY778Toast(@"讀取圖片失敗或超過12MB，原圖示未改變"); return; }
            if (strong.navigationController.topViewController!=strong) return;
            DY778PresentCommentIconCrop(strong,image,^(NSData *png){
                typeof(self) editor=weak; if (!editor || editor.selectionGeneration!=generation) return;
                NSError *error=nil; if (!DY778CommentSortSaveIconDataForStyle(png,style,&error)) DY778Toast(error.localizedDescription ?: @"儲存失敗，原圖示未改變");
                else DY778SetButtonAsset(DY778SortButtonAssetKey(style),nil);
                [editor.tableView reloadData];
            });
        });
    }];
}
@end
void DY778PresentCommentSortAppearanceEditor(UIViewController *source) {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(),^{ DY778PresentCommentSortAppearanceEditor(source); }); return; }
    if (source) DY778PresentController(source,[DY778CommentSortAppearanceEditor new]);
}
