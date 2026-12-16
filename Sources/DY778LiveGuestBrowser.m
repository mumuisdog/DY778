// 项目许可见 LICENSE，第三方声明见 NOTICE。
#import "DY778LiveGuestBrowser.h"
#import "DY778CredentialPage.h"
#import "DY778Core.h"
#import "DY778LiveGuestTransport.h"
#import "DY778LiveTools.h"

@interface DY778GuestBrowserController : DY778CredentialPage @end
@implementation DY778GuestBrowserController
- (void)readCandidate:(void (^)(NSDictionary *,NSString *))reply {
    if (DY778LiveToolsHasOpenRoom()) { reply(nil,@"請退出直播間後再更新遊客 ttwid。"); return; }
    [self.web.configuration.websiteDataStore.httpCookieStore getAllCookies:^(NSArray *cookies) {
        BOOL rejected=NO;
        NSString *value=DY778GuestCookieCandidate(cookies,NSDate.date,&rejected);
        reply(value.length ? @{@"identity":value} : nil, rejected ? @"網頁包含登入態，請返回後重新以遊客身份開啟。" : nil);
    }];
}
- (BOOL)storeCandidate:(NSDictionary *)candidate {
    if (DY778LiveToolsHasOpenRoom()) return NO;
    NSString *value=candidate[@"identity"];
    if (!value.length) return NO;
    DY778Set(@"liveTools.ttwid",value);
    return [value isEqual:DY778String(@"liveTools.ttwid")];
}
@end
void DY778PresentGuestBrowser(UIViewController *source) {
    if (DY778LiveToolsHasOpenRoom()) { DY778Toast(@"請退出直播間後再取得遊客 ttwid"); return; }
    DY778GuestBrowserController *page=[DY778GuestBrowserController new];
    page.title=@"取得遊客 ttwid"; page.startURL=[NSURL URLWithString:@"https://www.douyin.com/"];
    page.browserUserAgent=@"Mozilla/5.0 (iPhone; CPU iPhone OS 16_5 like Mac OS X) AppleWebKit/605.1.15 Version/16.5 Mobile/15E148 Safari/604.1";
    page.instructions=@"請保持遊客狀態。網頁簽發 ttwid 後會提示儲存。";
    page.resultTitle=@"遊客 ttwid 取得成功"; page.resultDetail=@"儲存到本機，供直播隱身模式使用。";
    page.savedMessage=@"遊客 ttwid 已儲存"; DY778PresentController(source,page);
}
