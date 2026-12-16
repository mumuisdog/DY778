// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778ToastPreferences.h"

NSString *const DY778ToastEnabledKey = @"toast.enabled";

NSArray<NSDictionary *> *DY778ToastCategories(void) {
    static NSArray *rows;
    @synchronized (NSProcessInfo.class) {
        if (!rows) rows = @[
            @{ @"id": @"general", @"key": @"toast.general", @"title": @"通用提示", @"detail": @"未分類提示、通用複製及未知 channel；不會漏過總開關。", @"channels": @[@"general", @"generic"] },
            @{ @"id": @"playback", @"key": @"toast.playback", @"title": @"倍速快進", @"detail": @"包含 3x 快進中、固定倍速與恢復原倍速。", @"channels": @[@"playback"] },
            @{ @"id": @"feed", @"key": @"toast.feed", @"title": @"推薦與廣告過濾", @"detail": @"已看過濾、低讚過濾及跳過廣告章節。", @"channels": @[@"feed-filter", @"adChapter"] },
            @{ @"id": @"comments", @"key": @"toast.comments", @"title": @"評論功能", @"detail": @"評論顯示、排序、藍字和確認操作的回饋。", @"channels": @[@"commentVisibility", @"comments", @"aiComment"] },
            @{ @"id": @"messages", @"key": @"toast.messages", @"title": @"訊息與編輯歷史", @"detail": @"訊息記錄、附件載入、原訊息定位及提醒設定。", @"channels": @[@"archive-location", @"messages"] },
            @{ @"id": @"account", @"key": @"toast.account", @"title": @"帳號切換", @"detail": @"帳號列表不可用等提示，不影響帳號切換本身。", @"channels": @[@"account"] },
            @{ @"id": @"backup", @"key": @"toast.backup", @"title": @"備份與還原", @"detail": @"備份校驗、儲存、暫存與清理回饋；確認彈窗不受影響。", @"channels": @[@"backup"] },
            @{ @"id": @"settings", @"key": @"toast.settings", @"title": @"設定與顯示", @"detail": @"恢復預設設定、顯示數字、連結和設定操作的回饋。", @"channels": @[@"settings"] },
            @{ @"id": @"spark", @"key": @"toast.spark", @"title": @"聊天火花", @"detail": @"聊天火花設定和恢復回饋。", @"channels": @[@"spark"] },
            @{ @"id": @"fansCheckin", @"key": @"toast.fansCheckin", @"title": @"粉絲團自動簽到", @"detail": @"簽到完成及計劃儲存回饋；關閉提示不影響每日簽到。", @"channels": @[@"fansCheckin"] },
            @{ @"id": @"livePoints", @"key": @"toast.livePoints", @"title": @"直播自動領積分", @"detail": @"實際領取積分的彙總提示；關閉提示不影響自動領取。", @"channels": @[@"livePoints"] },
            @{ @"id": @"liveLike", @"key": @"toast.liveLike", @"title": @"直播自動點讚", @"detail": @"點讚啟動、進度、結束及錯誤提示。", @"channels": @[@"liveLike"] },
            @{ @"id": @"lamp", @"key": @"toast.lamp", @"title": @"燈牌助手", @"detail": @"續燈與燈牌任務結果。", @"channels": @[@"lamp"] },
            @{ @"id": @"lucky", @"key": @"toast.lucky", @"title": @"普通福袋", @"detail": @"普通福袋參與、條件、跳過與結果提示。", @"channels": @[@"lucky"] },
            @{ @"id": @"superLucky", @"key": @"toast.superLucky", @"title": @"超級福袋", @"detail": @"超級福袋參與、任務與結果提示。", @"channels": @[@"superLucky"] },
            @{ @"id": @"redEnvelope", @"key": @"toast.redEnvelope", @"title": @"紅包助手", @"detail": @"紅包參與、1 鑽費用、進度與開獎結果。", @"channels": @[@"redEnvelope", @"redEnvelopeProgress", @"redEnvelopeResult", @"redEnvelopePaid"] },
            @{ @"id": @"liveTools", @"key": @"toast.liveTools", @"title": @"直播工具", @"detail": @"定時彈幕及互動操作回饋。", @"channels": @[@"liveTools"] },
            @{ @"id": @"liveIdentity", @"key": @"toast.liveIdentity", @"title": @"直播身份", @"detail": @"遊客進入、切換身份與身份狀態。", @"channels": @[@"liveIdentity", @"liveGuestEntry"] },
            @{ @"id": @"livePosition", @"key": @"toast.livePosition", @"title": @"直播卡片與懸浮外觀", @"detail": @"直播卡片顯示/隱藏、時長及懸浮入口的位置回饋。", @"channels": @[@"liveCardPosition", @"liveClockPosition", @"liveCardVisibility", @"livePosition"] },
            @{ @"id": @"liveRoom", @"key": @"toast.liveRoom", @"title": @"直播間跳轉", @"detail": @"直播跳轉、退出及導航回饋。", @"channels": @[@"liveJump", @"liveRoomRoute"] },
            @{ @"id": @"liveAnalysis", @"key": @"toast.liveAnalysis", @"title": @"直播資料與觀眾", @"detail": @"觀眾主頁、直播資料彈窗及本機副本回饋。", @"channels": @[@"liveAnalysis"] },
            @{ @"id": @"fans", @"key": @"toast.fans", @"title": @"粉絲與燈牌檔案", @"detail": @"粉絲檔案、燈牌庫的操作回饋。", @"channels": @[@"fans", @"fans-library"] },
            @{ @"id": @"radar", @"key": @"toast.radar", @"title": @"特別關注", @"detail": @"特別關注重新整理及檔案操作回饋。", @"channels": @[@"radar"] },
            @{ @"id": @"listClear", @"key": @"toast.listClear", @"title": @"列表清理", @"detail": @"清理任務的進度與結果；關閉不會停止正在執行的任務。", @"channels": @[@"listClear"] },
            @{ @"id": @"cache", @"key": @"toast.cache", @"title": @"快取清理", @"detail": @"自動及手動清理進度、停止和結果。", @"channels": @[@"cache", @"cache.manual"] },
            @{ @"id": @"shareParse", @"key": @"toast.shareParse", @"title": @"作品解析", @"detail": @"作品解析及結果回饋。", @"channels": @[@"share.parse"] },
            @{ @"id": @"shareDownload", @"key": @"toast.shareDownload", @"title": @"作品與音樂下載", @"detail": @"所有下載任務（含動態 token channel）的進度與結果。", @"channels": @[@"share.download.*"] },
            @{ @"id": @"shareAvatar", @"key": @"toast.shareAvatar", @"title": @"作者頭像儲存", @"detail": @"頭像準備、儲存、佔用及結果提示。", @"channels": @[@"share.avatar", @"share.avatar.busy"] },
        ];
    }
    return rows;
}

static NSDictionary *DY778ToastLegacyMessages(void) {
    static NSDictionary *messages;
    @synchronized (NSProcessInfo.class) {
        if (!messages) {
            NSDictionary *groups = @{
            @"account": @[
                @"目前版本的帳號切換入口不可用",
                @"帳號列表暫時無法開啟，請稍後重試"
            ],
            @"backup": @[
                @"另一項備份操作正在進行",
                @"備份已儲存到所選位置",
                @"備份已校驗並暫存",
                @"已安排清空操作",
                @"正在處理上一項備份操作，請稍候",
                @"正在校驗備份檔案…",
                @"正在生成完整備份…",
                @"請關閉目前彈窗後重新選擇備份",
                @"請等待備份操作完成"
            ],
            @"cache": @[
                @"正在停止本次清理"
            ],
            @"comments": @[
                @"已恢復六組預設藍字符號",
                @"目前列表暫無可排序的評論",
                @"暫未讀取到評論狀態，請稍後重試",
                @"系統照片選擇器暫不可用",
                @"請先開啟符號標記藍字",
                @"請先調整已有符號，避免新組與它們重疊",
                @"請先選擇預設藍字",
                @"請選擇可讀取的圖片",
                @"讀取圖片失敗或超過12MB，原圖示未改變"
            ],

            @"fans": @[
                @"個人簡介已複製",
                @"主播庫已儲存",
                @"暫未找到該主播",
                @"未新增項已複製",
                @"查詢結果已複製",
                @"等級膠囊樣式已儲存",
                @"請先登入抖音，再新增主播",
                @"帳號已變化，請返回後重新開啟主播庫",
                @"帳號已變化，請重新開啟主播庫"
            ],
            @"listClear": @[
                @"已有其他清理任務，請先完成或停止",
                @"已有清理任務正在進行，請先完成或停止",
                @"目前沒有進行中的清理任務",
                @"目前帳號資料未就緒，請先回到主頁重新整理",
                @"收藏夾資訊已變化，請重新讀取",
                @"此使用者已排除，可左滑移出排除列表或在篩選中調整規則",
                @"請先完成抖音驗證，再繼續讀取",
                @"請先登入目前帳號並重新整理帳號資料",
                @"請輸入1–30000之間的整數",
                @"帳號或任務已變化，請重新操作",
                @"帳號資料已變化，請重新進入"
            ],
            @"liveAnalysis": @[
                @"目前直播間或帳號狀態已變化，請重新開啟觀眾榜",
                @"暫時無法開啟該使用者主頁，請稍後重試",
                @"未能清除本機副本，請解鎖後重試",
                @"直播資料彈窗樣式已儲存",
                @"直播間或帳號已變化，已取消開啟主頁",
                @"觀眾榜已關閉，請重新開啟後點按使用者",
                @"觀眾榜未能關閉，請關閉後重新開啟榜單再試",
                @"觀眾榜正在切換，稍候點按使用者重試",
                @"該使用者未公開主頁，暫時無法跳轉",
                @"請先確認抖音已登入目前帳號"
            ],
            @"liveIdentity": @[
                @"已選目前帳號，輕點卡片進入",
                @"已選遊客身份，輕點卡片進入",
                @"目前直播連線尚未就緒，請稍後重試",
                @"目前連線已暫停，請退出直播間後重新進入",
                @"格式無效：只接受單個 ttwid，不接受完整 Cookie",
                @"正在切換身份，請稍候",
                @"狀態已變化，請退出直播間並檢查遊客配置後再開啟",
                @"直播間尚未就緒，請稍後再試",
                @"請先返回首頁登入帳號",
                @"請先退出直播間",
                @"請退出直播間後再取得遊客 ttwid"
            ],
            @"liveLike": @[
                @"已恢復推薦點讚節奏"
            ],
            @"livePosition": @[
                @"已恢復各頁面直播卡片的預設位置",
                @"已恢復懸浮入口位置",
                @"已恢復直播榜單入口位置",
                @"已恢復直播間時長的預設位置",
                @"直播卡片樣式已儲存",
                @"直播卡片身份入口已關閉",
                @"直播卡片身份入口已開啟",
                @"直播時長樣式已儲存"
            ],
            @"liveRoom": @[
                @"直播間尚未完成退出，請再試一次",
                @"直播面板未能顯示，請重新開啟"
            ],
            @"messages": @[
                @"作品入口未開啟，請稍後重試",
                @"刪除失敗，請重試",
                @"刪除未完成，請稍後重試",
                @"刪除未完成，請重試",
                @"前景提醒已開啟，背景通知需允許系統通知",
                @"已取消媒體載入",
                @"撤回提醒已開啟，僅對啟用防撤回的會話生效",
                @"撤回提醒已開啟，背景通知已允許",
                @"正在準備媒體 · 再次點按可取消",
                @"正在載入附件 · 再次點按可取消",
                @"此聊天已關閉防撤回",
                @"此聊天已開啟防撤回",
                @"訊息內容已複製",
                @"訊息資料已複製",
                @"編輯歷史已刪除",
                @"編輯提醒已開啟，僅對啟用編輯歷史的會話生效",
                @"編輯提醒已開啟，背景通知已允許",
                @"記錄已刪除",
                @"這條提醒屬於另一個帳號，請切換後查看",
                @"這條舊記錄缺少原訊息編號，無法準確定位"
            ],
            @"radar": @[
                @"已開啟對此人的特別關注",
                @"已暫停對此人的特別關注",
                @"暫時無法新增此人",
                @"請先在 DY778 → 特別關注開啟總開關"
            ],
            @"redEnvelope": @[
                @"已恢復紅包懸浮入口的預設位置",
                @"目前暫無有效紅包，等待新的紅包發放",
                @"目前隱身或遊客身份下自動參與暫時暫停，原設定會在恢復帳號身份後繼續"
            ],
            @"settings": @[
                @"已恢復目前帳號的全部數字",
                @"已恢復目前帳號的原始顯示",
                @"已恢復預設設定",
                @"顯示數字已更新",
                @"此作品已恢復原始數字",
                @"此作品已跟隨通用設定",
                @"此項已恢復原值",
                @"此項已跟隨通用設定",
                @"請輸入 0–999999999 的整數"
            ],
            @"shareDownload": @[
                @"未取得有效的背景音樂連結",
                @"該檔案正在下載或等待儲存"
            ],
            @"shareParse": @[
                @"已複製媒體 URL",
                @"暫未取得作品介面，請重新開啟分享欄",
                @"未取得到目前作品連結",
                @"解析介面地址無效",
                @"解析介面地址需以 url= 結尾"
            ],
            @"spark": @[
                @"會話資訊已變化，請重新開啟聊天資訊頁",
                @"已啟用火花自訂顯示",
                @"已恢復目前帳號的火花顯示",
                @"已恢復抖音原始顯示",
                @"已恢復此聊天的火花顯示",
                @"目前帳號暫無自訂火花，無需恢復",
                @"設定已儲存，開啟總開關後生效",
                @"請輸入 1–99999 的整數，原設定已保留",
                @"帳號已變化，請重新開啟火花設定"
            ],
            @"superLucky": @[
                @"已恢復超級福袋入口位置"
            ]
            };
            NSMutableDictionary *index = [NSMutableDictionary new];
            for (NSString *category in groups)
                for (NSString *text in groups[category]) index[text] = category;
            messages = [index copy];
        }
    }
    return messages;
}

NSDictionary<NSString *, NSNumber *> *DY778ToastDefaultValues(void) {
    NSMutableDictionary *values = [NSMutableDictionary dictionaryWithObject:@YES forKey:DY778ToastEnabledKey];
    for (NSDictionary *row in DY778ToastCategories()) values[row[@"key"]] = @YES;
    return [values copy];
}

NSString *DY778ToastCategoryForChannel(NSString *channel, NSString *message) {
    if (![channel isKindOfClass:NSString.class] || !channel.length ||
        [channel isEqual:@"general"] || [channel isEqual:@"generic"]) {
        return [message isKindOfClass:NSString.class] ? DY778ToastLegacyMessages()[message] ?: @"general" : @"general";
    }
    for (NSDictionary *row in DY778ToastCategories()) {
        for (NSString *pattern in row[@"channels"]) {
            if ([pattern hasSuffix:@"*"]) {
                if ([channel hasPrefix:[pattern substringToIndex:pattern.length - 1]]) return row[@"id"];
            } else if ([channel isEqual:pattern]) return row[@"id"];
        }
    }
    return @"general";
}
NSString *DY778ToastPreferenceKeyForChannel(NSString *channel, NSString *message) {
    return [@"toast." stringByAppendingString:DY778ToastCategoryForChannel(channel, message)];
}
static BOOL DY778ToastStoredEnabled(id value) {
    return [value isKindOfClass:NSNumber.class] ? [value boolValue] : YES;
}
BOOL DY778ToastAllowedByPreferences(NSDictionary *preferences, NSString *channel, NSString *message) {
    if (![preferences isKindOfClass:NSDictionary.class]) return YES;
    return DY778ToastStoredEnabled(preferences[DY778ToastEnabledKey]) &&
        DY778ToastStoredEnabled(preferences[DY778ToastPreferenceKeyForChannel(channel, message)]);
}

#if !defined(DY778_TOAST_POLICY_ONLY)
#import "DY778Core.h"

BOOL DY778ToastEnabledForChannel(NSString *channel, NSString *message) {
    NSUserDefaults *preferences = DY778Preferences();
    return DY778ToastStoredEnabled([preferences objectForKey:DY778ToastEnabledKey]) &&
        DY778ToastStoredEnabled([preferences objectForKey:DY778ToastPreferenceKeyForChannel(channel, message)]);
}

UIViewController *DY778ToastSettingsController(void) {
    return DY778SettingsPageController(@"toast.preferences");
}

#endif
