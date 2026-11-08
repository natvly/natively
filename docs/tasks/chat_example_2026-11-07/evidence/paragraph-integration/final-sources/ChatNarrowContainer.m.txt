#import <UIKit/UIKit.h>
#import <objc/runtime.h>

// Disposable acceptance host. Only the outer container is constrained; the
// normal Natively application and UIKit navigation bar lay themselves out.
@interface ChatNarrowContainer : UIViewController
@property(nonatomic,strong) UIViewController *application;
@end
@implementation ChatNarrowContainer
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    [self addChildViewController:self.application];
    UIView *content = self.application.view;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:content];
    CGFloat width = [NSProcessInfo.processInfo.environment[@"CHAT_ACCEPTANCE_WIDTH"] doubleValue];
    [NSLayoutConstraint activateConstraints:@[
        [content.widthAnchor constraintEqualToConstant:width],
        [content.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [content.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [content.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    [self.application didMoveToParentViewController:self];
}
- (void)record:(UIView *)view rows:(NSMutableArray *)rows {
    NSString *kind = NSStringFromClass(view.class);
    if ([view isKindOfClass:UINavigationBar.class] || [view isKindOfClass:UILabel.class] ||
        [view isKindOfClass:UIButton.class] || [kind containsString:@"NativelySubtreeSlot"]) {
        CGRect rect = [view convertRect:view.bounds toView:self.view];
        NSMutableDictionary *row = [@{@"class":kind, @"id":[NSString stringWithFormat:@"%p", view],
            @"frame":NSStringFromCGRect(rect), @"hidden":@(view.hidden)} mutableCopy];
        if ([view isKindOfClass:UILabel.class]) row[@"text"] = ((UILabel *)view).text ?: @"";
        if ([view isKindOfClass:UIButton.class]) row[@"label"] = view.accessibilityLabel ?: @"";
        [rows addObject:row];
    }
    for (UIView *child in view.subviews) [self record:child rows:rows];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    NSMutableArray *rows = [NSMutableArray array];
    [self record:self.application.view rows:rows];
    NSData *data = [NSJSONSerialization dataWithJSONObject:rows options:NSJSONWritingPrettyPrinted error:nil];
    NSString *directory = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    [data writeToFile:[directory stringByAppendingPathComponent:@"actual-narrow-header.json"] atomically:YES];
}
@end

static void (*originalSetRoot)(UIWindow *, SEL, UIViewController *);
static void setAcceptanceRoot(UIWindow *window, SEL command, UIViewController *root) {
    if ([NSStringFromClass(root.class) containsString:@"NativelyViewController"] &&
        NSProcessInfo.processInfo.environment[@"CHAT_ACCEPTANCE_WIDTH"] != nil) {
        ChatNarrowContainer *container = [ChatNarrowContainer new];
        container.application = root;
        originalSetRoot(window, command, container);
    } else {
        originalSetRoot(window, command, root);
    }
}
__attribute__((constructor)) static void installAcceptanceContainer(void) {
    Method method = class_getInstanceMethod(UIWindow.class, @selector(setRootViewController:));
    originalSetRoot = (void *)method_getImplementation(method);
    method_setImplementation(method, (IMP)setAcceptanceRoot);
}
