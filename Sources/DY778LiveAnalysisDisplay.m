// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778LiveAnalysisDisplay.h"

extern NSUserDefaults *DY778Preferences(void);
@interface DY778LADisplayCatalogStorage : NSObject @end
@implementation DY778LADisplayCatalogStorage @end
NSArray<NSDictionary<NSString *,NSString *> *> *DY778LADisplayCatalog(void) {
    static NSArray *catalog;
    @synchronized(DY778LADisplayCatalogStorage.class) {
    if (!catalog) catalog=@[
        @{ @"key":@"liveAnalysis.display.currentAnchor", @"title":@"目前主播卡片", @"detail":@"僅顯示或隱藏目前房間的主播資料卡；不改變房間歸屬。", @"icon":@"person.crop.square", @"group":@"主播與榜單" },
        @{ @"key":@"liveAnalysis.display.top100", @"title":@"百強主播列表", @"detail":@"顯示或隱藏百強列表；後台業務與進入直播間的校驗保持不變。", @"icon":@"list.number", @"group":@"主播與榜單" },
        @{ @"key":@"liveAnalysis.display.anchorRank", @"title":@"主播排名", @"detail":@"目前主播及百強卡片的排名標記。", @"icon":@"number", @"group":@"主播與榜單" },
        @{ @"key":@"liveAnalysis.display.anchorAvatar", @"title":@"主播頭像", @"detail":@"目前主播及百強卡片的頭像。", @"icon":@"person.crop.circle", @"group":@"主播與榜單" },
        @{ @"key":@"liveAnalysis.display.anchorHandle", @"title":@"主播抖音號", @"detail":@"目前主播及百強卡片的抖音號。", @"icon":@"at", @"group":@"主播與榜單" },
        @{ @"key":@"liveAnalysis.display.anchorStatus", @"title":@"直播狀態", @"detail":@"卡片內直播中、已下播狀態；錯誤和權限提示始終保留。", @"icon":@"dot.radiowaves.left.and.right", @"group":@"主播與榜單" },
        @{ @"key":@"liveAnalysis.display.updatedAt", @"title":@"資料更新時間", @"detail":@"卡片及榜單的更新時間；不影響重新整理頻率。", @"icon":@"clock", @"group":@"主播與榜單" },
        @{ @"key":@"liveAnalysis.display.popularity", @"title":@"人氣數值", @"detail":@"人氣榜數值及區間說明。", @"icon":@"flame", @"group":@"直播指標" },
        @{ @"key":@"liveAnalysis.display.online", @"title":@"線上人數", @"detail":@"目前直播間線上人數。", @"icon":@"person.2", @"group":@"直播指標" },
        @{ @"key":@"liveAnalysis.display.newFollowers", @"title":@"新增粉絲", @"detail":@"直播間回應中的漲粉數量；沒有提供時明確標記。", @"icon":@"person.badge.plus", @"group":@"直播指標" },
        @{ @"key":@"liveAnalysis.display.help", @"title":@"助力人數", @"detail":@"官方榜單返回的助力人數或說明。", @"icon":@"hands.clap", @"group":@"直播指標" },
        @{ @"key":@"liveAnalysis.display.total", @"title":@"累計觀看", @"detail":@"本場累計觀看人次。", @"icon":@"eye", @"group":@"直播指標" },
        @{ @"key":@"liveAnalysis.display.likes", @"title":@"點讚數量", @"detail":@"官方回應中的本場點讚數量。", @"icon":@"heart", @"group":@"直播指標" },
        @{ @"key":@"liveAnalysis.display.fanClubTotal", @"title":@"粉絲團人數", @"detail":@"主播粉絲團的總人數；未取得時保留提示。", @"icon":@"star", @"group":@"直播指標" },
        @{ @"key":@"liveAnalysis.display.pkEntry", @"title":@"PK 入口", @"detail":@"目前主播及百強卡片內的 PK 按鈕；仍需實際有效 PK 狀態。", @"icon":@"bolt", @"group":@"PK 與貢獻" },
        @{ @"key":@"liveAnalysis.display.pkSummary", @"title":@"PK 即時排名", @"detail":@"PK 頁頂部各主播排名、分數。", @"icon":@"chart.bar.xaxis", @"group":@"PK 與貢獻" },
        @{ @"key":@"liveAnalysis.display.pkTeamTotals", @"title":@"PK 隊伍總分", @"detail":@"PK 排名卡片中的隊伍總分。", @"icon":@"person.3.fill", @"group":@"PK 與貢獻" },
        @{ @"key":@"liveAnalysis.display.pkGap", @"title":@"PK 分差", @"detail":@"PK 排名卡片中的領先或落後分差。", @"icon":@"arrow.left.arrow.right", @"group":@"PK 與貢獻" },
        @{ @"key":@"liveAnalysis.display.pkContributions", @"title":@"PK 貢獻列表", @"detail":@"按主播摺疊的貢獻名單；不停止本場業務與安全檢查。", @"icon":@"list.bullet", @"group":@"PK 與貢獻" },
        @{ @"key":@"liveAnalysis.display.contributorCount", @"title":@"貢獻名單人數", @"detail":@"主播節頭中目前已取得的名單人數，不宣稱是全部觀眾。", @"icon":@"person.2", @"group":@"PK 與貢獻" },
        @{ @"key":@"liveAnalysis.display.contributorRank", @"title":@"貢獻者排名", @"detail":@"插件貢獻列表的排名序號。", @"icon":@"number", @"group":@"PK 與貢獻" },
        @{ @"key":@"liveAnalysis.display.contributorAvatar", @"title":@"貢獻者頭像", @"detail":@"插件貢獻列表的觀眾頭像。", @"icon":@"person.crop.circle", @"group":@"PK 與貢獻" },
        @{ @"key":@"liveAnalysis.display.contributorScore", @"title":@"貢獻數值", @"detail":@"插件貢獻列表與節頭合計數值；不會修改官方貢獻資料。", @"icon":@"chart.bar", @"group":@"PK 與貢獻" },
        @{ @"key":@"liveAnalysis.display.contributorSource", @"title":@"貢獻來源說明", @"detail":@"行內的房間貢獻或本場 PK 標籤；隱藏時仍不合併不同來源的數值。", @"icon":@"info.circle", @"group":@"PK 與貢獻" },
        @{ @"key":@"liveAnalysis.display.contributorGroup", @"title":@"貢獻所屬主播", @"detail":@"顯示觀眾行的所屬主播或分組。", @"icon":@"person.crop.square", @"group":@"PK 與貢獻" },
        @{ @"key":@"liveAnalysis.display.giftOrdinal", @"title":@"禮物明細序號", @"detail":@"貢獻者禮物明細內的序號。", @"icon":@"number", @"group":@"禮物明細" },
        @{ @"key":@"liveAnalysis.display.giftImage", @"title":@"禮物明細圖示", @"detail":@"貢獻者禮物明細內的圖示。", @"icon":@"gift", @"group":@"禮物明細" },
        @{ @"key":@"liveAnalysis.display.giftCount", @"title":@"禮物數量", @"detail":@"本次收到的禮物數量。", @"icon":@"plus.square", @"group":@"禮物明細" },
        @{ @"key":@"liveAnalysis.display.giftUnit", @"title":@"禮物單價", @"detail":@"已取得的禮物單價；未知不估算。", @"icon":@"diamond", @"group":@"禮物明細" },
        @{ @"key":@"liveAnalysis.display.giftTotal", @"title":@"禮物合計", @"detail":@"本次收到的禮物合計；覆蓋範圍說明始終保留。", @"icon":@"sum", @"group":@"禮物明細" }
    ];
    return catalog;
    }
}
NSDictionary<NSString *,NSNumber *> *DY778LADisplayDefaultValues(void) {
    NSMutableDictionary *result=[NSMutableDictionary new];
    for (NSDictionary *row in DY778LADisplayCatalog()) result[row[@"key"]]=@YES;
    return result.copy;
}
BOOL DY778LADisplayEnabled(NSString *key) {
    if (![key isKindOfClass:NSString.class] || !key.length) return YES;
    NSString *full=[key hasPrefix:@"liveAnalysis.display."] ? key : [@"liveAnalysis.display." stringByAppendingString:key];
    BOOL known=NO; for (NSDictionary *row in DY778LADisplayCatalog()) if ([row[@"key"] isEqual:full]) { known=YES; break; }
    if (!known) return YES;
    id value=[DY778Preferences() objectForKey:full];

    if (![value isKindOfClass:NSNumber.class]) return YES;
    return [value boolValue];
}
NSDictionary<NSString *,NSNumber *> *DY778LADisplaySnapshot(void) {
    NSMutableDictionary *result=[NSMutableDictionary new];
    for (NSDictionary *row in DY778LADisplayCatalog()) result[row[@"key"]]=@(DY778LADisplayEnabled(row[@"key"]));
    return result.copy;
}
