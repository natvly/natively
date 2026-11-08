#import <UIKit/UIKit.h>
#import <objc/runtime.h>
static NSFileHandle *traceFile;
static void (*originalOffset)(id, SEL, CGPoint);
static void (*originalAnimatedOffset)(id, SEL, CGPoint, BOOL);
static void recordWrite(UIScrollView *view, NSString *writer, CGPoint target) {
    if (!traceFile) return;
    NSDictionary *record = @{
        @"t": @(CACurrentMediaTime()), @"writer": writer,
        @"from": @[@(view.contentOffset.x), @(view.contentOffset.y)],
        @"to": @[@(target.x), @(target.y)],
        @"viewport": @[@(view.bounds.size.width), @(view.bounds.size.height)],
        @"content": @[@(view.contentSize.width), @(view.contentSize.height)],
        @"tracking": @(view.tracking), @"dragging": @(view.dragging),
        @"decelerating": @(view.decelerating), @"stack": NSThread.callStackSymbols
    };
    [traceFile writeData:[NSJSONSerialization dataWithJSONObject:record options:0 error:nil]];
    [traceFile writeData:[@"\n" dataUsingEncoding:NSUTF8StringEncoding]];
}
static void tracedOffset(UIScrollView *view, SEL selector, CGPoint point) {
    recordWrite(view, @"setContentOffset", point);
    originalOffset(view, selector, point);
}
static void tracedAnimatedOffset(UIScrollView *view, SEL selector, CGPoint point, BOOL animated) {
    recordWrite(view, animated ? @"setContentOffset:animated:YES" : @"setContentOffset:animated:NO", point);
    originalAnimatedOffset(view, selector, point, animated);
}
__attribute__((constructor)) static void installScrollWriteTrace(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        Class type = NSClassFromString(@"Runner.NativelyScrollView");
        if (!type) return;
        NSString *path = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"scroll-writes.jsonl"];
        [[NSFileManager defaultManager] createFileAtPath:path contents:nil attributes:nil];
        traceFile = [NSFileHandle fileHandleForWritingAtPath:path];
        SEL offset = @selector(setContentOffset:);
        Method baseOffset = class_getInstanceMethod(type, offset);
        originalOffset = (void *)method_getImplementation(baseOffset);
        class_addMethod(type, offset, (IMP)tracedOffset, method_getTypeEncoding(baseOffset));
        SEL animated = @selector(setContentOffset:animated:);
        Method baseAnimated = class_getInstanceMethod(type, animated);
        originalAnimatedOffset = (void *)method_getImplementation(baseAnimated);
        class_addMethod(type, animated, (IMP)tracedAnimatedOffset, method_getTypeEncoding(baseAnimated));
    });
}
