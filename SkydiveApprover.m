#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>

static NSDictionary *configuration;
static NSStatusItem *statusItem;
static NSMenuItem *toggleItem;
static AXUIElementRef lastPressedButton;
static BOOL enabled;
static NSUInteger approvalCount;

static id attribute(AXUIElementRef element, NSString *name) {
    CFTypeRef value=NULL;
    if (AXUIElementCopyAttributeValue(element,(__bridge CFStringRef)name,&value)!=kAXErrorSuccess)
        return nil;
    return CFBridgingRelease(value);
}

static NSArray *children(AXUIElementRef element) {
    id value=attribute(element,@"AXChildren");
    return [value isKindOfClass:NSArray.class] ? value : @[];
}

static BOOL matchesConfiguredButton(AXUIElementRef element) {
    for (NSString *name in configuration[@"ButtonAttributes"])
        if (![[attribute(element,name) description]
              isEqual:[configuration[@"ButtonAttributes"][name] description]]) return NO;

    CFArrayRef actionNames=NULL;
    BOOL supportsAction=NO;
    if (AXUIElementCopyActionNames(element,&actionNames)==kAXErrorSuccess && actionNames) {
        supportsAction=[(__bridge NSArray *)actionNames containsObject:configuration[@"ButtonAction"]];
        CFRelease(actionNames);
    }
    return supportsAction;
}

static AXUIElementRef findButton(AXUIElementRef element, NSUInteger depth) {
    if (depth>30) return NULL;
    if (matchesConfiguredButton(element)) {
        CFRetain(element);
        return element;
    }
    for (id child in children(element)) {
        AXUIElementRef found=findButton((__bridge AXUIElementRef)child,depth+1);
        if (found) return found;
    }
    return NULL;
}

static void setLastButton(AXUIElementRef button) {
    if (lastPressedButton) CFRelease(lastPressedButton);
    lastPressedButton=button;
    if (lastPressedButton) CFRetain(lastPressedButton);
}

static AXUIElementRef locateButton(void) {
    for (NSString *bundleID in configuration[@"BundleIdentifiers"])
        for (NSRunningApplication *application in
             [NSRunningApplication runningApplicationsWithBundleIdentifier:bundleID]) {
            AXUIElementRef app=AXUIElementCreateApplication(application.processIdentifier);
            AXUIElementSetMessagingTimeout(app,0.25);
            for (id window in attribute(app,@"AXWindows")?:@[]) {
                AXUIElementRef button=findButton((__bridge AXUIElementRef)window,0);
                if (button) {
                    CFRelease(app);
                    return button;
                }
            }
            CFRelease(app);
        }
    return NULL;
}

static void updateStatus(void) {
    BOOL trusted=AXIsProcessTrusted();
    statusItem.button.title=!trusted?@"SA •":enabled?@"SA ✓":@"SA";
    statusItem.button.toolTip=!trusted?@"Accessibility permission required":
        enabled?@"Skydive automatic approval enabled":@"Skydive automatic approval disabled";
    toggleItem.state=enabled?NSControlStateValueOn:NSControlStateValueOff;
}

static void poll(void) {
    updateStatus();
    if (!enabled || !AXIsProcessTrusted()) return;

    AXUIElementRef button=locateButton();
    if (!button) {
        setLastButton(NULL);
        return;
    }
    if (!lastPressedButton || !CFEqual(button,lastPressedButton)) {
        AXError result=AXUIElementPerformAction(button,
            (__bridge CFStringRef)configuration[@"ButtonAction"]);
        if (result==kAXErrorSuccess) {
            approvalCount++;
            setLastButton(button);
            statusItem.button.toolTip=[NSString stringWithFormat:@"Approved %lu Skydive prompt%@",
                (unsigned long)approvalCount,approvalCount==1?@"":@"s"];
        }
    }
    CFRelease(button);
}

static BOOL validConfiguration(void) {
    return [configuration[@"BundleIdentifiers"] isKindOfClass:NSArray.class] &&
        [configuration[@"BundleIdentifiers"] count]>0 &&
        [configuration[@"ButtonAttributes"] isKindOfClass:NSDictionary.class] &&
        [configuration[@"ButtonAttributes"] count]>0 &&
        [configuration[@"ButtonAction"] isKindOfClass:NSString.class] &&
        [configuration[@"PollInterval"] doubleValue]>=0.1;
}

@interface AppDelegate : NSObject <NSApplicationDelegate>
@end

@implementation AppDelegate
- (void)toggle:(id)sender {
    enabled=!enabled;
    updateStatus();
    poll();
}
- (void)openAccessibility:(id)sender {
    [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:
        @"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"]];
}
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    statusItem=[NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    NSMenu *menu=[NSMenu new];
    toggleItem=[menu addItemWithTitle:@"Automatically Approve Skydive"
        action:@selector(toggle:) keyEquivalent:@""];
    toggleItem.target=self;
    [menu addItemWithTitle:@"Open Accessibility Settings"
        action:@selector(openAccessibility:) keyEquivalent:@""].target=self;
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"Quit" action:@selector(terminate:)
        keyEquivalent:@"q"].target=NSApp;
    statusItem.menu=menu;

    updateStatus();
    if (!AXIsProcessTrusted())
        AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)
            @{(__bridge NSString *)kAXTrustedCheckOptionPrompt:@YES});
    [NSTimer scheduledTimerWithTimeInterval:[configuration[@"PollInterval"] doubleValue]
        repeats:YES block:^(NSTimer *timer) { (void)timer; poll(); }];
}
- (void)applicationWillTerminate:(NSNotification *)notification {
    if (lastPressedButton) CFRelease(lastPressedButton);
}
@end

int main(int argc, const char **argv) {
    @autoreleasepool {
        NSString *path=[NSBundle.mainBundle pathForResource:@"Config" ofType:@"plist"];
        configuration=[NSDictionary dictionaryWithContentsOfFile:path];
        if (!validConfiguration()) {
            fprintf(stderr,"Invalid or missing Config.plist\n");
            return 1;
        }
        for (int index=1;index<argc;index++)
            if (!strcmp(argv[index],"--enable")) enabled=YES;
        [NSApplication sharedApplication];
        __attribute__((objc_precise_lifetime)) AppDelegate *delegate=[AppDelegate new];
        NSApp.delegate=delegate;
        [NSApp run];
        (void)delegate;
    }
    return 0;
}
