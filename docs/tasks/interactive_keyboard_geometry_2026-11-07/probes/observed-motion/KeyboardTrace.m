#import <UIKit/UIKit.h>
#import <objc/runtime.h>

// Disposable sampling evidence; never linked into the framework or application.
@interface KeyboardTrace : NSObject
@property(nonatomic, strong) NSFileHandle *file;
@property(nonatomic) CFTimeInterval started;
@end

static KeyboardTrace *activeTrace;
static IMP originalResign;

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
- (void)write:(NSDictionary *)record {
    NSData *data = [NSJSONSerialization dataWithJSONObject:record options:NSJSONWritingSortedKeys error:nil];
    [self.file writeData:data];
    [self.file writeData:[@"\n" dataUsingEncoding:NSUTF8StringEncoding]];
}
- (void)recordResign:(UITextView *)editor {
    if (!editor.isFirstResponder) return;

    [self write:@{
        @"kind": @"resign",
        @"t": @(CACurrentMediaTime() - self.started),
        @"editor": [NSString stringWithFormat:@"%p", editor],
        @"focused": @(editor.isFirstResponder),
        @"stack": NSThread.callStackSymbols
    }];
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
- (UITextView *)readerAnchor:(UIView *)view {
    if ([view isKindOfClass:UITextView.class] && [((UITextView *)view).text isEqualToString:@"Archive note 2: sounds good! 🌱"]) return (UITextView *)view;
    for (UIView *child in view.subviews) {
        UITextView *found = [self readerAnchor:child];
        if (found) return found;
    }
    return nil;
}
- (void)collectDates:(UIView *)view into:(NSMutableArray *)dates {
    if ([view isKindOfClass:UILabel.class] && [((UILabel *)view).text isEqualToString:@"Thursday"]) {
        [dates addObject:@{
            @"identity": [NSString stringWithFormat:@"%p", view],
            @"parent": [NSString stringWithFormat:@"%p", view.superview],
            @"frame": [self bounds:view presented:NO],
            @"parentFrame": [self bounds:view.superview presented:NO]
        }];
    }
    for (UIView *child in view.subviews) [self collectDates:child into:dates];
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
    NSMutableArray *dates = [NSMutableArray array];
    [self collectDates:viewport into:dates];
    NSDictionary *record = @{
        @"kind": @"sample",
        @"t": @(CACurrentMediaTime() - self.started),
        @"guide": NSStringFromCGRect(observation.superview.keyboardLayoutGuide.layoutFrame),
        @"observationModel": [self bounds:observation presented:NO],
        @"observationPaint": [self bounds:observation presented:YES],
        @"editorModel": [self bounds:editor presented:NO],
        @"editorPaint": [self bounds:editor presented:YES],
        @"viewportModel": [self bounds:viewport presented:NO],
        @"viewportPaint": [self bounds:viewport presented:YES],
        @"scrollOffset": @[@(viewport.contentOffset.x), @(viewport.contentOffset.y)],
        @"contentSize": @[@(viewport.contentSize.width), @(viewport.contentSize.height)],
        @"adjustedInsets": @[@(viewport.adjustedContentInset.top), @(viewport.adjustedContentInset.bottom)],
        @"readerAnchor": [self bounds:[self readerAnchor:viewport] presented:YES],
        @"dates": dates,
        @"observation": [NSString stringWithFormat:@"%p", observation],
        @"observationParent": [NSString stringWithFormat:@"%p", observation.superview],
        @"editorWindow": [NSString stringWithFormat:@"%p", editor.window],
        @"observationWindow": [NSString stringWithFormat:@"%p", observation.window],
        @"editor": [NSString stringWithFormat:@"%p", editor],
        @"focused": @(editor.isFirstResponder),
        @"draft": editor.text ?: @"",
        @"selection": @[@(editor.selectedRange.location), @(editor.selectedRange.length)],
        @"composing": @(editor.markedTextRange != nil),
        @"animations": observation.layer.animationKeys ?: @[]
    };
    [self write:record];
}
@end

// Observation only: record the native caller and invoke its original operation once.
static BOOL observedResign(UITextView *editor, SEL selector) {
    [activeTrace recordResign:editor];
    return ((BOOL (*)(id, SEL))originalResign)(editor, selector);
}

__attribute__((constructor)) static void startKeyboardTrace(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        KeyboardTrace *trace = [KeyboardTrace new];
        activeTrace = trace;
        Method method = class_getInstanceMethod(UITextView.class, @selector(resignFirstResponder));
        originalResign = method_getImplementation(method);
        if (!class_addMethod(UITextView.class, @selector(resignFirstResponder), (IMP)observedResign, method_getTypeEncoding(method))) {
            method_setImplementation(method, (IMP)observedResign);
        }

        CADisplayLink *link = [CADisplayLink displayLinkWithTarget:trace selector:@selector(sample:)];
        [link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    });
}
