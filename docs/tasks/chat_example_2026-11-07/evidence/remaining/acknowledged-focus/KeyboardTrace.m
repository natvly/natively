#import <UIKit/UIKit.h>
#import <objc/runtime.h>

// Disposable sampling evidence; never linked into the framework or application.
@interface KeyboardTrace : NSObject
@property(nonatomic, strong) NSFileHandle *file;
@property(nonatomic) CFTimeInterval started;
@end
@implementation KeyboardTrace
- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    NSString *path = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"integrated-keyboard.jsonl"];
    [[NSFileManager defaultManager] createFileAtPath:path contents:nil attributes:nil];
    self.file = [NSFileHandle fileHandleForWritingAtPath:path];
    self.started = CACurrentMediaTime();
    return self;
}
- (void)visit:(UIView *)view observation:(UIView **)observation editor:(UITextView **)editor viewport:(UIScrollView **)viewport {
    if ([NSStringFromClass(view.class) containsString:@"NativelyKeyboardObservation"]) *observation = view;
    if ([view isKindOfClass:UITextView.class] && ((UITextView *)view).editable) *editor = (UITextView *)view;
    if ([NSStringFromClass(view.class) containsString:@"NativelyScrollView"]) *viewport = (UIScrollView *)view;
    for (UIView *child in view.subviews) [self visit:child observation:observation editor:editor viewport:viewport];
}
- (NSArray *)bounds:(UIView *)view presented:(BOOL)presented {
    if (!view) return @[];
    CALayer *layer = presented ? view.layer.presentationLayer : view.layer;
    CALayer *root = presented ? view.window.layer.presentationLayer : view.window.layer;
    CGRect rect = [layer convertRect:layer.bounds toLayer:root];
    return @[@(rect.origin.x), @(rect.origin.y), @(rect.size.width), @(rect.size.height)];
}
- (void)sample:(CADisplayLink *)link {
    UIView *observation = nil; UITextView *editor = nil; UIScrollView *viewport = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            [self visit:window observation:&observation editor:&editor viewport:&viewport];
        }
    }
    if (!observation || !editor) return;
    NSDictionary *record = @{
        @"t": @(CACurrentMediaTime() - self.started),
        @"guide": NSStringFromCGRect(observation.superview.keyboardLayoutGuide.layoutFrame),
        @"observationModel": [self bounds:observation presented:NO],
        @"observationPaint": [self bounds:observation presented:YES],
        @"editorModel": [self bounds:editor presented:NO],
        @"editorPaint": [self bounds:editor presented:YES],
        @"viewportModel": [self bounds:viewport presented:NO],
        @"viewportPaint": [self bounds:viewport presented:YES],
        @"editor": [NSString stringWithFormat:@"%p", editor],
        @"focused": @(editor.isFirstResponder),
        @"draft": editor.text ?: @"",
        @"selection": NSStringFromRange(editor.selectedRange),
        @"hasMarkedText": @(editor.markedTextRange != nil),
        @"viewportOffset": viewport ? @[@(viewport.contentOffset.x), @(viewport.contentOffset.y)] : @[],
        @"animations": observation.layer.animationKeys ?: @[]
    };
    NSData *data = [NSJSONSerialization dataWithJSONObject:record options:NSJSONWritingSortedKeys error:nil];
    [self.file writeData:data]; [self.file writeData:[@"\n" dataUsingEncoding:NSUTF8StringEncoding]];
}
@end
__attribute__((constructor)) static void startKeyboardTrace(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        KeyboardTrace *trace = [KeyboardTrace new];
        CADisplayLink *link = [CADisplayLink displayLinkWithTarget:trace selector:@selector(sample:)];
        [link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    });
}
